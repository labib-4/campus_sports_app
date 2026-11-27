import os
import numpy as np
import tensorflow as tf

def generate_and_export_model():
    print("Generating sports ML model...")
    # Set seed for reproducible weights
    np.random.seed(42)
    tf.random.set_seed(42)

    # Synthetic Sports dataset: 3000 samples
    # Features (4):
    # 0: duration (0.0 to 1.0 -> 0 to 4 hours)
    # 1: participantDensity (0.0 to 1.0 -> 0% to 100% capacity)
    # 2: playerEnergy (0.0 to 1.0 -> exhausted to fully energized)
    # 3: weatherFactor (0.0 to 1.0 -> comfortable to extreme heat/humidity)
    N = 3000
    X = np.random.uniform(0.0, 1.0, size=(N, 4)).astype(np.float32)

    duration = X[:, 0]
    participants = X[:, 1]
    player_energy = X[:, 2]
    weather = X[:, 3]

    # Target 1: Match Intensity (0.0 - 1.0)
    match_intensity = np.clip(
        0.35 * participants + 0.35 * duration + 0.30 * weather + np.random.normal(0, 0.03, N),
        0.05, 0.98
    )

    # Target 2: Readiness Score (0.0 - 1.0)
    readiness = np.clip(
        0.60 * player_energy + 0.20 * (1.0 - weather * 0.7) + 0.20 * (1.0 - duration * 0.6) + np.random.normal(0, 0.03, N),
        0.05, 0.98
    )

    # Target 3: Performance / Win Confidence Index (0.0 - 1.0)
    performance = np.clip(
        0.45 * readiness + 0.35 * player_energy + 0.20 * (1.0 - match_intensity * 0.5) + np.random.normal(0, 0.03, N),
        0.05, 0.98
    )

    Y = np.stack([match_intensity, readiness, performance], axis=-1).astype(np.float32)

    # Create Keras Model
    model = tf.keras.Sequential([
        tf.keras.layers.Input(shape=(4,), name="sports_features"),
        tf.keras.layers.Dense(32, activation="relu", name="dense_1"),
        tf.keras.layers.Dense(16, activation="relu", name="dense_2"),
        tf.keras.layers.Dense(3, activation="sigmoid", name="predictions")
    ])

    model.compile(optimizer="adam", loss="mse", metrics=["mae"])
    model.fit(X, Y, epochs=25, batch_size=32, verbose=0)

    # Test sample inference
    sample_input = np.array([[0.5, 0.8, 0.85, 0.3]], dtype=np.float32)
    sample_output = model.predict(sample_input, verbose=0)
    print(f"Sample prediction for {sample_input}:")
    print(f"  Intensity: {sample_output[0][0]:.3f}, Readiness: {sample_output[0][1]:.3f}, Performance: {sample_output[0][2]:.3f}")

    # Convert to TensorFlow Lite
    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    converter.optimizations = [tf.lite.Optimize.DEFAULT]
    tflite_model = converter.convert()

    output_dir = "assets/ml"
    os.makedirs(output_dir, exist_ok=True)
    model_path = os.path.join(output_dir, "sports_prediction_model.tflite")
    
    with open(model_path, "wb") as f:
        f.write(tflite_model)

    print(f"TFLite model successfully saved to: {model_path} ({len(tflite_model)} bytes)")

    # Verify model with LiteRT interpreter
    interpreter = tf.lite.Interpreter(model_content=tflite_model)
    interpreter.allocate_tensors()
    input_details = interpreter.get_input_details()
    output_details = interpreter.get_output_details()

    print(f"LiteRT Input Details: shape={input_details[0]['shape']}, dtype={input_details[0]['dtype']}")
    print(f"LiteRT Output Details: shape={output_details[0]['shape']}, dtype={output_details[0]['dtype']}")

    interpreter.set_tensor(input_details[0]['index'], sample_input)
    interpreter.invoke()
    tflite_output = interpreter.get_tensor(output_details[0]['index'])
    print(f"LiteRT Verification Output: {tflite_output}")

if __name__ == "__main__":
    generate_and_export_model()
