"""VALANJI AI on Modal: the API on CPU, Qwen3-14B-AWQ on an L4 GPU.

    modal deploy ai/modal_app.py

The code is cloned from the public GitHub repository at VALANJI_REF, so this one
file is all a deploy needs. Needs a Modal secret named "valanji" with
DATABASE_URL and SUPABASE_URL (see ai/README.md).

The model has no public address: only the API can call it, and the API only
answers signed-in VALANJI users. Both stop when idle (serverless billing).
"""
import os
import subprocess
import time

import modal

REPO = "https://github.com/VISHNUVS-1315/VALANJI-STARTUP.git"
REF = os.environ.get("VALANJI_REF") or "valanji-ui"
MODEL = "Qwen/Qwen3-14B-AWQ"
EMBEDDER = "intfloat/multilingual-e5-small"
PORT = 8000

app = modal.App("valanji-ai")
weights = modal.Volume.from_name("valanji-weights", create_if_missing=True)

gpu_image = modal.Image.debian_slim(python_version="3.12").uv_pip_install(
    "vllm==0.34.0", "httpx"
)

api_image = (
    modal.Image.debian_slim(python_version="3.12")
    .apt_install("git")
    .pip_install("torch", index_url="https://download.pytorch.org/whl/cpu")
    .pip_install("sentence-transformers>=3")
    .run_commands(
        'python -c "from sentence_transformers import SentenceTransformer; '
        f"SentenceTransformer('{EMBEDDER}')\""
    )
    .run_commands(
        f"git clone {REPO} /src && git -C /src checkout {REF}",
        "pip install -r /src/backend/requirements.txt",
        "cp -r /src/backend/app /root/app && cp -r /src/knowledge /root/knowledge",
    )
    .env({"KNOWLEDGE_DIR": "/root/knowledge"})
)


@app.cls(
    image=gpu_image,
    gpu="L4",
    volumes={"/root/.cache/huggingface": weights},
    max_containers=1,  # caps the bill
    scaledown_window=5 * 60,  # stay warm for follow-up questions
    startup_timeout=30 * 60,  # the first start downloads the weights
    timeout=10 * 60,
    restrict_modal_access=True,
)
@modal.concurrent(max_inputs=8)
class Model:
    @modal.enter()
    def start(self):
        import httpx

        self.server = subprocess.Popen(
            [
                "vllm", "serve", MODEL,
                "--host", "127.0.0.1",
                "--port", str(PORT),
                "--max-model-len", "8192",
                "--gpu-memory-utilization", "0.90",
            ]
        )
        while True:
            if self.server.poll() is not None:
                raise RuntimeError("vLLM stopped while starting; see the logs")
            try:
                if httpx.get(f"http://127.0.0.1:{PORT}/health").status_code == 200:
                    return
            except httpx.HTTPError:
                pass
            time.sleep(3)

    @modal.method()
    async def complete(self, request: dict) -> str:
        import httpx

        async with httpx.AsyncClient(timeout=300) as client:
            res = await client.post(
                f"http://127.0.0.1:{PORT}/v1/chat/completions", json=request
            )
        res.raise_for_status()
        return res.json()["choices"][0]["message"]["content"]

    @modal.exit()
    def stop(self):
        self.server.terminate()


# Not restricted: it has to call Model.
@app.function(
    image=api_image,
    secrets=[modal.Secret.from_name("valanji")],
    max_containers=1,  # keeps the per-farmer limits in one place
    memory=2048,
    timeout=10 * 60,
)
@modal.concurrent(max_inputs=50)
@modal.asgi_app()
def api():
    # The database tables are applied separately (database/migrations), so the
    # login used here cannot change the schema.
    from app import ai
    from app.main import app as fastapi_app

    async def on_gpu(messages):
        return await Model().complete.remote.aio(ai.completion_request(messages))

    ai.generate = on_gpu
    return fastapi_app
