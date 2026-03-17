import 'package:flutter/material.dart';

class LegalPage extends StatelessWidget {
  final String title;
  final String content;

  const LegalPage({super.key, required this.title, required this.content});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Text(
          content,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5),
        ),
      ),
    );
  }
}

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalPage(
      title: "Privacy Policy",
      content: """
**Privacy Policy for Delight Kitchen**

**1. Information We Collect**
We collect information you provide directly to us, such as your name, email address, phone number, and delivery address when you create an account or subscribe to a meal plan.

**2. How We Use Your Information**
We use your information to:
- Provide and deliver the meal services you request.
- Process transactions and send you related information.
- Communicate with you about your orders, account, and offers.

**3. Data Security**
We implement reasonable security measures to help protect your personal information. However, no security system is impenetrable, and we cannot guarantee the security of our systems 100%.

**4. Contact Us**
If you have any questions about this Privacy Policy, please contact us at support@delightkitchen.com.
      """,
    );
  }
}

class TermsOfServicePage extends StatelessWidget {
  const TermsOfServicePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalPage(
      title: "Terms of Service",
      content: """
**Terms of Service for Delight Kitchen**

**1. Acceptance of Terms**
By accessing or using our services, you agree to be bound by these Terms. If you do not agree to these Terms, you may not use our services.

**2. Subscriptions and Payments**
- Subscriptions are prepaid.
- Payments are processed securely via third-party gateways (e.g., PhonePe).
- Refunds are subject to our Refund Policy.

**3. Cancellations and Leaves**
- You may mark a leave up to 5 times per month.
- Leaves must be marked before the cut-off time (e.g., 8 PM the previous day) to be eligible for a validity extension.

**4. User Conduct**
You agree not to misuse our services or help anyone else do so.

**5. Changes to Terms**
We may modify these Terms at any time. If we do, we will post the modified Terms on this page.
      """,
    );
  }
}
