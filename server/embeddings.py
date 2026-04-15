# embeddings.py
from typing import List
from google import genai
from langchain_core.embeddings import Embeddings
from config import GEMINI_API_KEY


class GeminiEmbeddings(Embeddings):
    """LangChain-compatible embeddings using google-genai SDK + gemini-embedding-001."""

    def __init__(self, model: str = "gemini-embedding-001"):
        self.model = model
        self.client = genai.Client(api_key=GEMINI_API_KEY)

    def embed_documents(self, texts: List[str]) -> List[List[float]]:
        all_embeddings = []
        for i in range(0, len(texts), 100):
            batch = texts[i : i + 100]
            result = self.client.models.embed_content(
                model=self.model,
                contents=batch,
            )
            all_embeddings.extend([e.values for e in result.embeddings])
        return all_embeddings

    def embed_query(self, text: str) -> List[float]:
        result = self.client.models.embed_content(
            model=self.model,
            contents=text,
        )
        return result.embeddings[0].values
