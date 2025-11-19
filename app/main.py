from fastapi import FastAPI
import time
import math

app = FastAPI()

@app.get("/health")
def health():
    return {"status": "ok"}

@app.get("/cpu-burn")
def cpu_burn(seconds: int = 2, complexity: int = 200000):
    """Artificial CPU workload to trigger autoscaling.
    seconds: approximate duration to keep busy
    complexity: loop size controlling CPU usage
    """
    end_time = time.time() + seconds
    iterations = 0
    while time.time() < end_time:
        # Perform meaningless math to consume CPU cycles
        _ = math.sqrt(iterations % 1000) * math.sin(iterations % 360)
        iterations += 1
        if iterations > complexity:
            iterations = 0
    return {"burn": "done", "duration": seconds}

@app.get("/")
def root():
    return {"message": "Autoscaling demo API", "endpoints": ["/health", "/cpu-burn"]}
