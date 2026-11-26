
from pathlib import Path
from contextlib import asynccontextmanager

import joblib
import pandas as pd
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field, ConfigDict
import firebase_admin
from firebase_admin import auth, firestore
from fastapi import Depends, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
BASE_DIR = Path(__file__).resolve().parent
MODEL_PATH = BASE_DIR / "model.joblib"

# Initialize Firebase Admin using server credentials.
if not firebase_admin._apps:
    firebase_admin.initialize_app()

faculty_db = firestore.client()
bearer_scheme = HTTPBearer()


def verify_faculty(
    credentials: HTTPAuthorizationCredentials = Depends(bearer_scheme),
) -> str:
    try:
        decoded = auth.verify_id_token(
            credentials.credentials,
            check_revoked=True,
        )
    except (auth.InvalidIdTokenError,
            auth.ExpiredIdTokenError,
            auth.RevokedIdTokenError,
            ValueError):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired Firebase token",
        )

    faculty_uid = decoded["uid"]

    try:
        faculty_doc = (
            faculty_db.collection("faculty")
            .document(faculty_uid)
            .get()
        )
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Unable to verify faculty authorization",
        ) from exc

    if not faculty_doc.exists:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Faculty access not approved",
        )

    data = faculty_doc.to_dict() or {}

    if data.get("active") is not True or data.get("role") != "faculty":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Faculty account is not authorized",
        )

    return faculty_uid

model_bundle = {}


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Load only a model file you trained or trust.
    if not MODEL_PATH.is_file():
        raise RuntimeError("model.joblib is missing")

    model_bundle.update(joblib.load(MODEL_PATH))

    required = {"model", "features", "model_version"}
    if not required.issubset(model_bundle):
        raise RuntimeError("Saved model bundle is incomplete")

    yield
    model_bundle.clear()


app = FastAPI(
    title="Student Performance Prediction API",
    description="Educational ML prediction prototype",
    version="1.0",
    lifespan=lifespan,
)


class StudentInput(BaseModel):
    model_config = ConfigDict(extra="forbid")

    G1: int = Field(ge=0, le=20)
    G2: int = Field(ge=0, le=20)
    studytime: int = Field(ge=1, le=4)
    failures: int = Field(ge=0, le=4)


@app.get("/")
def home():
    return {
        "message": "Student Performance ML API is running"
    }


@app.get("/health")
def health():
    return {
        "status": "ok",
        "model_version": model_bundle["model_version"],
    }


@app.post("/predict")
def predict(
    student: StudentInput,
    faculty_uid: str = Depends(verify_faculty),
):
    model = model_bundle["model"]
    features = model_bundle["features"]

    values = student.model_dump()
    input_frame = pd.DataFrame([values])[features]

    try:
        prediction = int(model.predict(input_frame)[0])

        classes = list(model.classes_)
        support_index = classes.index(1)

        probabilities = model.predict_proba(input_frame)[0]
        support_probability = float(
            probabilities[support_index]
        )

    except Exception as exc:
        raise HTTPException(
            status_code=500,
            detail="Unable to generate prediction"
        ) from exc

    return {
        "prediction": prediction,
        "category": (
            "Needs Academic Support"
            if prediction == 1
            else "Other Performance"
        ),
        "support_probability": round(
            support_probability, 4
        ),
        "model_version": model_bundle["model_version"],
        "note": (
            "Prototype trained on secondary-school data. "
            "Not validated for engineering students."
        ),
    }
