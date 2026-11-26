
import pandas as pd

# Read the downloaded CSV file.
df = pd.read_csv("data/student-mat.csv", sep=";")

print("Dataset loaded successfully!")

print("\nNumber of rows and columns:")
print(df.shape)

print("\nFirst five rows:")
print(df.head())

print("\nAvailable columns:")
print(df.columns.tolist())

print("\nMissing values:")
print(df.isnull().sum())

print("\nFinal grade statistics:")
print(df["G3"].describe())
