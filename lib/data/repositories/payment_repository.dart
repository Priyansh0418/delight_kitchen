import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/payment_constants.dart';

class PaymentRepository {
  bool _isSdkInitialized = false;

  Future<void> initSDK() async {
    // No SDK init needed for API flow
    if (_isSdkInitialized) return;
    _isSdkInitialized = true;
  }

  Future<Map<String, dynamic>> startTransaction({
    required String transactionId,
    required double amount,
    required String userId,
    required String redirectUrl,
  }) async {
    // 1. Create Body
    Map<String, dynamic> body = {
      "merchantId": PaymentConstants.merchantId,
      "merchantTransactionId": transactionId,
      "merchantUserId": userId,
      "amount": (amount * 100).toInt(), // In paisa
      "redirectUrl":
          redirectUrl, // For web flow, this is where PhonePe redirects after success
      "redirectMode": "POST",
      "callbackUrl": PaymentConstants.callbackUrl,
      "mobileNumber": "9999999999",
      "paymentInstrument": {"type": "PAY_PAGE"},
    };

    // 2. Encode to Base64
    String bodyPayload = base64Encode(utf8.encode(jsonEncode(body)));

    // 3. Generate Checksum
    String dataToHash = "$bodyPayload/pg/v1/pay${PaymentConstants.saltKey}";
    var bytes = utf8.encode(dataToHash);
    var digest = sha256.convert(bytes);
    String checksum = "$digest###${PaymentConstants.saltIndex}";

    // 4. Call API Directly (Bypass Native SDK)
    try {
      final response = await http.post(
        Uri.parse("${PaymentConstants.apiBaseUrl}/pg/v1/pay"),
        headers: {"Content-Type": "application/json", "X-VERIFY": checksum},
        body: jsonEncode({"request": bodyPayload}),
      );

      debugPrint("PhonePe API Response: ${response.body}");

      if (response.statusCode == 200) {
        final resBody = jsonDecode(response.body);
        if (resBody['success'] == true) {
          final url =
              resBody['data']['instrumentResponse']['redirectInfo']['url'];

          if (url != null) {
            // Launch the Web Payment Page
            final uri = Uri.parse(url);
            if (await canLaunchUrl(uri)) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
              return {
                "status": "SUCCESS",
                "message": "Redirecting to Payment Page",
              };
            } else {
              return {
                "status": "FAILURE",
                "message": "Could not launch payment URL",
              };
            }
          }
        }
        return {
          "status": "FAILURE",
          "message": resBody['message'] ?? "Unknown Error",
        };
      } else {
        return {
          "status": "FAILURE",
          "message": "HTTP ${response.statusCode}: ${response.body}",
        };
      }
    } catch (e) {
      debugPrint("Payment API Error: $e");
      return {"status": "ERROR", "message": e.toString()};
    }
  }

  // Check Status API (For Web Flow)
  Future<Map<String, dynamic>> checkTransactionStatus(
    String transactionId,
  ) async {
    try {
      String saltKey = PaymentConstants.saltKey;
      String saltIndex = PaymentConstants.saltIndex;
      String merchantId = PaymentConstants.merchantId;

      String path = "/pg/v1/status/$merchantId/$transactionId";
      String dataToHash = path + saltKey;

      var bytes = utf8.encode(dataToHash);
      var digest = sha256.convert(bytes);
      String checksum = "$digest###$saltIndex";

      final response = await http.get(
        Uri.parse("${PaymentConstants.apiBaseUrl}$path"),
        headers: {
          "Content-Type": "application/json",
          "X-VERIFY": checksum,
          "X-MERCHANT-ID": merchantId,
        },
      );

      debugPrint("PhonePe Status Response: ${response.body}");

      if (response.statusCode == 200) {
        final resBody = jsonDecode(response.body);
        if (resBody['code'] == "PAYMENT_SUCCESS") {
          return {"status": "SUCCESS", "message": "Payment Verified"};
        } else if (resBody['code'] == "PAYMENT_PENDING") {
          return {"status": "PENDING", "message": "Payment Pending"};
        } else {
          return {
            "status": "FAILURE",
            "message": resBody['message'] ?? "Failed",
          };
        }
      }
      return {"status": "FAILURE", "message": "HTTP ${response.statusCode}"};
    } catch (e) {
      return {"status": "ERROR", "message": e.toString()};
    }
  }
}
