# rag.py
from langchain_community.vectorstores import FAISS
from langchain_google_genai import ChatGoogleGenerativeAI
from embeddings import GeminiEmbeddings
from langchain_core.prompts import ChatPromptTemplate
from langchain_core.output_parsers import StrOutputParser
from langchain_core.runnables import RunnablePassthrough, RunnableParallel
from config import GEMINI_API_KEY

RAG_PROMPT = ChatPromptTemplate.from_messages([
    (
        "system",
        (
            "You are a helpful assistant. Answer the user's question using ONLY "
            "the context provided below. If the answer is not in the context, say "
            "'I don't know based on the provided document.'\n\n"
            "Context:\n{context}"
        ),
    ),
    ("human", "{question}"),
])


def _format_docs(docs):
    return "\n\n".join(doc.page_content for doc in docs)


def load_qa_chain():
    embeddings = GeminiEmbeddings()

    db = FAISS.load_local(
        "faiss_index",
        embeddings,
        allow_dangerous_deserialization=True,
    )

    retriever = db.as_retriever(
        search_type="similarity",
        search_kwargs={"k": 4},
    )

    llm = ChatGoogleGenerativeAI(
        model="gemini-1.5-flash",
        temperature=0,
        google_api_key=GEMINI_API_KEY,
    )

    # LCEL chain — returns {"result": str, "source_documents": list[Document]}
    rag_chain = (
        RunnableParallel(
            source_documents=(retriever),
            question=RunnablePassthrough(),
        )
        | RunnablePassthrough.assign(
            context=lambda x: _format_docs(x["source_documents"]),
        )
        | RunnableParallel(
            result=RAG_PROMPT | llm | StrOutputParser(),
            source_documents=lambda x: x["source_documents"],
        )
    )

    return rag_chain
