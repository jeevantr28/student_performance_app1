
from pathlib import Path

import joblib
import pandas as pd

from sklearn.dummy import DummyClassifier
from sklearn.ensemble import RandomForestClassifier
from sklearn.impute import SimpleImputer
from sklearn.metrics import (
    accuracy_score,
    classification_report,
    confusion_matrix,
    f1_score,
    precision_score,
    recall_score,
)
from sklearn.model_selection import train_test_split
from sklearn.pipeline import Pipeline

# ----------------------------------------
# 1. Paths and configuration
# ----------------------------------------

BASE_DIR = Path(__file__).resolve().parent
DATA_PATH = BASE_DIR / "data" / "student-mat.csv"
MODEL_PATH = BASE_DIR / "model.joblib"

FEATURES = [
    "G1",
    "G2",
    "studytime",
    "failures",
]

TARGET_COLUMN = "G3"
SUPPORT_THRESHOLD = 10

# ----------------------------------------
# 2. Load dataset
# ----------------------------------------

df = pd.read_csv(DATA_PATH, sep=";")

required_columns = FEATURES + [TARGET_COLUMN]

missing_columns = [
    column for column in required_columns
    if column not in df.columns
]

if missing_columns:
    raise ValueError(
        f"Missing columns: {missing_columns}"
    )

print("Dataset loaded:", df.shape)

# ----------------------------------------
# 3. Prepare the data
# ----------------------------------------

for column in required_columns:
    df[column] = pd.to_numeric(
        df[column],
        errors="coerce"
    )

# We need known final grades for training.
df = df.dropna(subset=[TARGET_COLUMN])

# Remove invalid target grades.
df = df[
    df[TARGET_COLUMN].between(0, 20)
].copy()

# 1 = Needs academic support
# 0 = Does not meet support threshold
df["needs_support"] = (
    df[TARGET_COLUMN] < SUPPORT_THRESHOLD
).astype(int)

X = df[FEATURES]
y = df["needs_support"]

print("\nClass distribution:")
print(y.value_counts().sort_index())

if y.nunique() != 2:
    raise ValueError(
        "Dataset must contain both target classes."
    )

# ----------------------------------------
# 4. Train/test split
# ----------------------------------------

X_train, X_test, y_train, y_test = (
    train_test_split(
        X,
        y,
        test_size=0.20,
        random_state=42,
        stratify=y,
    )
)

print("\nTraining records:", len(X_train))
print("Testing records:", len(X_test))

# ----------------------------------------
# 5. Baseline model
# ----------------------------------------

baseline = DummyClassifier(
    strategy="most_frequent"
)

baseline.fit(X_train, y_train)

baseline_predictions = baseline.predict(X_test)

print("\n--- Baseline Results ---")
print(
    "Accuracy:",
    round(
        accuracy_score(y_test, baseline_predictions),
        4
    )
)
print(
    "F1 (needs support):",
    round(
        f1_score(
            y_test,
            baseline_predictions,
            zero_division=0
        ),
        4
    )
)

# ----------------------------------------
# 6. Random Forest model
# ----------------------------------------

model = Pipeline([
    (
        "imputer",
        SimpleImputer(strategy="median")
    ),
    (
        "classifier",
        RandomForestClassifier(
            n_estimators=200,
            max_depth=8,
            min_samples_leaf=3,
            random_state=42,
            n_jobs=-1,
        )
    ),
])

model.fit(X_train, y_train)

predictions = model.predict(X_test)

# ----------------------------------------
# 7. Evaluate the model
# ----------------------------------------

print("\n--- Random Forest Results ---")

print(
    "Accuracy:",
    round(accuracy_score(y_test, predictions), 4)
)

print(
    "Precision (needs support):",
    round(
        precision_score(
            y_test, predictions, zero_division=0
        ),
        4
    )
)

print(
    "Recall (needs support):",
    round(
        recall_score(
            y_test, predictions, zero_division=0
        ),
        4
    )
)

print(
    "F1 (needs support):",
    round(
        f1_score(
            y_test, predictions, zero_division=0
        ),
        4
    )
)

print("\nClassification report:")
print(
    classification_report(
        y_test,
        predictions,
        labels=[0, 1],
        target_names=[
            "Other performance",
            "Needs support"
        ],
        zero_division=0,
    )
)

print("\nConfusion matrix:")
print(
    confusion_matrix(
        y_test,
        predictions,
        labels=[0, 1]
    )
)

# ----------------------------------------
# 8. Save trained model
# ----------------------------------------

model_bundle = {
    "model": model,
    "features": FEATURES,
    "threshold": SUPPORT_THRESHOLD,
    "model_version": "uci-math-v1",
}

joblib.dump(model_bundle, MODEL_PATH)

print("\nModel saved successfully!")
print("Model location:", MODEL_PATH)

# ----------------------------------------
# 9. Test one example prediction
# ----------------------------------------

example = pd.DataFrame([{
    "G1": 9,
    "G2": 10,
    "studytime": 2,
    "failures": 1,
}])

prediction = int(model.predict(example)[0])
probability = model.predict_proba(example)[0]

class_index = list(
    model.named_steps["classifier"].classes_
).index(1)

print("\n--- Example Prediction ---")
print("Inputs:", example.iloc[0].to_dict())
print(
    "Predicted category:",
    "Needs support" if prediction == 1
    else "Other performance"
)
print(
    "Estimated model probability of support category:",
    round(float(probability[class_index]), 4)
)
