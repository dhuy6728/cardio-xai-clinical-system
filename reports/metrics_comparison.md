# Cardiovascular Disease Prediction: Model Comparison

*Evaluated on Holdout Test Set (N = 13,691)*

| Model                        |   ROC-AUC |   Recall |   Precision |   F1-Score |   Accuracy |   Inference_Sec |
|------------------------------|-----------|----------|-------------|------------|------------|-----------------|
| XGBoost (Optuna Tuned)       |    0.8016 |   0.6936 |      0.7498 |     0.7206 |     0.7337 |          0.0292 |
| XGBoost (Baseline)           |    0.8003 |   0.6907 |      0.7520 |     0.7200 |     0.7341 |          0.0185 |
| Random Forest                |    0.7998 |   0.6883 |      0.7539 |     0.7196 |     0.7344 |          0.0730 |
| Support Vector Machine (SVM) |    0.7875 |   0.6731 |      0.7550 |     0.7117 |     0.7300 |          4.5373 |

*Selected Champion Model for Phase 3 (XAI) and Phase 4 (Dashboard):* **XGBoost (Optuna Tuned)**
