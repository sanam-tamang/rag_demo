import os
import shutil
import tempfile

from fastapi import FastAPI, File, HTTPException, UploadFile
from pydantic import BaseModel

from ingest import build_vectorstore
from rag import load_qa_chain

app = FastAPI(title="Gemini RAG API")


# ---------- Schemas ----------

class QueryRequest(BaseModel):
    question: str


class QueryResponse(BaseModel):
    answer: str
    sources: list[str]


# ---------- Routes ----------

@app.get("/")
def root():
    return {"status": "ok", "message": "Gemini RAG API is running"}


@app.post("/upload", summary="Upload a PDF and build the FAISS vector index")
async def upload_pdf(file: UploadFile = File(...)):
    """Accept a PDF file, ingest it, and store the FAISS index on disk."""
    if not file.filename.endswith(".pdf"):
        raise HTTPException(status_code=400, detail="Only PDF files are supported.")

    # Save to a temp file so PyPDFLoader can read it by path
    with tempfile.NamedTemporaryFile(delete=False, suffix=".pdf") as tmp:
        shutil.copyfileobj(file.file, tmp)
        tmp_path = tmp.name

    try:
        build_vectorstore(tmp_path)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Ingestion failed: {str(e)}")
    finally:
        os.unlink(tmp_path)

    return {"message": f"'{file.filename}' ingested successfully. Index is ready."}


@app.post("/ask", response_model=QueryResponse, summary="Ask a question against the indexed PDF")
def ask_question(request: QueryRequest):
    """Run a RAG query over the FAISS index using Gemini."""
    if not os.path.exists("faiss_index"):
        raise HTTPException(
            status_code=400,
            detail="No index found. Please upload a PDF first via POST /upload.",
        )

    try:
        qa_chain = load_qa_chain()
        result = qa_chain.invoke({"query": request.question})
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"RAG pipeline error: {str(e)}")

    answer = result.get("result", "")
    source_docs = result.get("source_documents", [])
    sources = [
        f"Page {doc.metadata.get('page', '?')} — {doc.metadata.get('source', 'unknown')}"
        for doc in source_docs
    ]

    return QueryResponse(answer=answer, sources=sources)

