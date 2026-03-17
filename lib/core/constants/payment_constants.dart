class PaymentConstants {
  static const String environment =
      "SANDBOX"; // Change to "PRODUCTION" for real money
  static const String merchantId =
      "PGTESTPAYUAT86"; // Replace with Real Merchant ID
  static const String saltKey =
      "96434309-7796-489d-8924-ab56988a6076"; // Replace with Real Salt Key
  static const String saltIndex = "1";

  static const String callbackUrl = "https://webhook.site/callback-url";
  static const String packageName = "com.example.delight_kitchen";

  // Dynamic Base URL based on Environment
  static String get apiBaseUrl => environment == "PRODUCTION"
      ? "https://api.phonepe.com/apis/hermes"
      : "https://api-preprod.phonepe.com/apis/pg-sandbox";
}
