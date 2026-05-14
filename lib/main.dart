import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:english_words/english_words.dart';
import 'dart:convert';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OTP Verification',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Segoe UI',
        brightness: Brightness.dark,
      ),
      home: OtpScreen(),
    );
  }
}

class OtpScreen extends StatefulWidget {
  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> with TickerProviderStateMixin {
  final TextEditingController _phoneController = TextEditingController();
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());

  bool _isSending = false;
  bool _isVerifying = false;
  bool _otpSent = false;
  bool _verified = false;
  String _statusMessage = '';

  late AnimationController _slideController;
  late Animation<Offset> _slideAnimation;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  // Twilio credentials (passed via --dart-define at runtime)
  static const String _accountSid = String.fromEnvironment('TWILIO_ACCOUNT_SID');
  static const String _authToken = String.fromEnvironment('TWILIO_AUTH_TOKEN');
  static const String _verifySid = String.fromEnvironment('TWILIO_VERIFY_SID');

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      duration: Duration(milliseconds: 600),
      vsync: this,
    );
    _slideAnimation = Tween<Offset>(
      begin: Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));

    _pulseController = AnimationController(
      duration: Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _phoneController.dispose();
    for (var c in _otpControllers) {
      c.dispose();
    }
    for (var f in _otpFocusNodes) {
      f.dispose();
    }
    _slideController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  String get _otpCode =>
      _otpControllers.map((c) => c.text).join();

  Future<void> _sendOtp(String phoneNumber) async {
    final url = Uri.parse(
      'https://verify.twilio.com/v2/Services/$_verifySid/Verifications',
    );
    final credentials = base64Encode(utf8.encode('$_accountSid:$_authToken'));

    final response = await http.post(
      url,
      headers: {
        'Authorization': 'Basic $credentials',
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: {
        'To': phoneNumber,
        'Channel': 'sms',
      },
    );

    if (response.statusCode == 201) {
      setState(() {
        _otpSent = true;
        _statusMessage = 'OTP sent! Check your SMS 📱';
      });
      _slideController.forward();
    } else {
      final body = jsonDecode(response.body);
      setState(() {
        _statusMessage = body['message'] ?? 'Failed to send OTP';
      });
    }
  }

  Future<void> _verifyOtp(String phoneNumber, String code) async {
    final url = Uri.parse(
      'https://verify.twilio.com/v2/Services/$_verifySid/VerificationCheck',
    );
    final credentials = base64Encode(utf8.encode('$_accountSid:$_authToken'));

    final response = await http.post(
      url,
      headers: {
        'Authorization': 'Basic $credentials',
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: {
        'To': phoneNumber,
        'Code': code,
      },
    );

    final body = jsonDecode(response.body);

    if (response.statusCode == 200 && body['status'] == 'approved') {
      setState(() {
        _verified = true;
        _statusMessage = 'Verified successfully! ✅';
      });
      // Navigate to Namer page after a short delay
      await Future.delayed(Duration(milliseconds: 800));
      if (mounted) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => NamerPage(),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return FadeTransition(opacity: animation, child: child);
            },
            transitionDuration: Duration(milliseconds: 500),
          ),
        );
      }
    } else {
      setState(() {
        _statusMessage = 'Invalid OTP. Try again ❌';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0F0C29),
              Color(0xFF302B63),
              Color(0xFF24243E),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // App icon with glow effect
                  _buildAppIcon(),
                  SizedBox(height: 32),

                  // Title
                  Text(
                    _otpSent ? 'Verify OTP' : 'Phone Verification',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    _otpSent
                        ? 'Enter the 6-digit code sent to your phone'
                        : 'We\'ll send you a one-time verification code',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white60,
                      height: 1.5,
                    ),
                  ),
                  SizedBox(height: 40),

                  // Main card
                  _buildMainCard(),

                  SizedBox(height: 24),

                  // Status message
                  if (_statusMessage.isNotEmpty)
                    AnimatedOpacity(
                      opacity: 1.0,
                      duration: Duration(milliseconds: 300),
                      child: Container(
                        padding:
                            EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        decoration: BoxDecoration(
                          color: _getStatusColor().withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _getStatusColor().withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _getStatusIcon(),
                              color: _getStatusColor(),
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _statusMessage,
                                style: TextStyle(
                                  color: _getStatusColor(),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppIcon() {
    return AnimatedBuilder(
      listenable: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _pulseAnimation.value,
          child: Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0xFF667EEA).withOpacity(0.4),
                  blurRadius: 30,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: Icon(
              _verified
                  ? Icons.check_rounded
                  : _otpSent
                      ? Icons.sms_rounded
                      : Icons.phone_android_rounded,
              size: 40,
              color: Colors.white,
            ),
          ),
        );
      },
    );
  }

  Widget _buildMainCard() {
    return Container(
      constraints: BoxConstraints(maxWidth: 400),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Colors.white.withOpacity(0.07),
        border: Border.all(
          color: Colors.white.withOpacity(0.12),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 30,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            children: [
              if (!_otpSent) _buildPhoneInput(),
              if (_otpSent) _buildOtpInput(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneInput() {
    return Column(
      children: [
        // Phone input field
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.white.withOpacity(0.06),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              letterSpacing: 1.5,
            ),
            decoration: InputDecoration(
              hintText: '+91 9360944598',
              hintStyle: TextStyle(color: Colors.white30),
              prefixIcon: Padding(
                padding: EdgeInsets.all(12),
                child: Container(
                  padding: EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Color(0xFF667EEA).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.phone_rounded,
                    color: Color(0xFF667EEA),
                    size: 20,
                  ),
                ),
              ),
              border: InputBorder.none,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            ),
          ),
        ),
        SizedBox(height: 24),

        // Send OTP button
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            onPressed: _isSending
                ? null
                : () async {
                    final phone = _phoneController.text.trim();
                    if (phone.isEmpty) {
                      setState(() {
                        _statusMessage = 'Please enter your phone number';
                      });
                      return;
                    }
                    setState(() {
                      _isSending = true;
                      _statusMessage = 'Sending OTP...';
                    });
                    try {
                      await _sendOtp(phone);
                    } catch (e) {
                      setState(() {
                        _statusMessage = 'Network error. Try again.';
                      });
                    } finally {
                      setState(() {
                        _isSending = false;
                      });
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              padding: EdgeInsets.zero,
            ),
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Container(
                alignment: Alignment.center,
                child: _isSending
                    ? SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Send OTP',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded,
                              color: Colors.white, size: 20),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOtpInput() {
    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _slideController,
        child: Column(
          children: [
            // Phone number display
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Color(0xFF667EEA).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.phone_rounded,
                      color: Color(0xFF667EEA), size: 16),
                  SizedBox(width: 8),
                  Text(
                    _phoneController.text,
                    style: TextStyle(
                      color: Color(0xFF667EEA),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _otpSent = false;
                        _statusMessage = '';
                        for (var c in _otpControllers) {
                          c.clear();
                        }
                      });
                      _slideController.reset();
                    },
                    child: Icon(Icons.edit_rounded,
                        color: Colors.white38, size: 14),
                  ),
                ],
              ),
            ),
            SizedBox(height: 28),

            // OTP input boxes
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(6, (index) {
                return Container(
                  width: 48,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _otpControllers[index].text.isNotEmpty
                          ? Color(0xFF667EEA).withOpacity(0.6)
                          : Colors.white.withOpacity(0.1),
                      width: 1.5,
                    ),
                  ),
                  child: TextField(
                    controller: _otpControllers[index],
                    focusNode: _otpFocusNodes[index],
                    keyboardType: TextInputType.number,
                    maxLength: 1,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      border: InputBorder.none,
                    ),
                    onChanged: (value) {
                      setState(() {});
                      if (value.isNotEmpty && index < 5) {
                        _otpFocusNodes[index + 1].requestFocus();
                      }
                      if (value.isEmpty && index > 0) {
                        _otpFocusNodes[index - 1].requestFocus();
                      }
                    },
                  ),
                );
              }),
            ),
            SizedBox(height: 28),

            // Verify button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isVerifying
                    ? null
                    : () async {
                        final code = _otpCode;
                        if (code.length < 6) {
                          setState(() {
                            _statusMessage = 'Please enter the complete OTP';
                          });
                          return;
                        }
                        setState(() {
                          _isVerifying = true;
                          _statusMessage = 'Verifying...';
                        });
                        try {
                          await _verifyOtp(
                            _phoneController.text.trim(),
                            code,
                          );
                        } catch (e) {
                          setState(() {
                            _statusMessage = 'Network error. Try again.';
                          });
                        } finally {
                          setState(() {
                            _isVerifying = false;
                          });
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: EdgeInsets.zero,
                ),
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: _verified
                          ? [Color(0xFF11998E), Color(0xFF38EF7D)]
                          : [Color(0xFF667EEA), Color(0xFF764BA2)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Container(
                    alignment: Alignment.center,
                    child: _isVerifying
                        ? SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _verified ? 'Verified ✓' : 'Verify OTP',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                  ),
                ),
              ),
            ),
            SizedBox(height: 16),

            // Resend option
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Didn\'t receive the code? ',
                  style: TextStyle(color: Colors.white38, fontSize: 13),
                ),
                GestureDetector(
                  onTap: _isSending
                      ? null
                      : () async {
                          setState(() {
                            _isSending = true;
                            _statusMessage = 'Resending OTP...';
                            for (var c in _otpControllers) {
                              c.clear();
                            }
                          });
                          try {
                            await _sendOtp(_phoneController.text.trim());
                          } catch (e) {
                            setState(() {
                              _statusMessage = 'Failed to resend';
                            });
                          } finally {
                            setState(() {
                              _isSending = false;
                            });
                          }
                        },
                  child: Text(
                    'Resend',
                    style: TextStyle(
                      color: Color(0xFF667EEA),
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor() {
    if (_statusMessage.contains('✅') ||
        _statusMessage.contains('sent') ||
        _statusMessage.contains('Verified')) {
      return Color(0xFF38EF7D);
    }
    if (_statusMessage.contains('Sending') ||
        _statusMessage.contains('Verifying') ||
        _statusMessage.contains('Resending')) {
      return Color(0xFF667EEA);
    }
    return Color(0xFFFF6B6B);
  }

  IconData _getStatusIcon() {
    if (_statusMessage.contains('✅') ||
        _statusMessage.contains('sent') ||
        _statusMessage.contains('Verified')) {
      return Icons.check_circle_rounded;
    }
    if (_statusMessage.contains('Sending') ||
        _statusMessage.contains('Verifying') ||
        _statusMessage.contains('Resending')) {
      return Icons.hourglass_top_rounded;
    }
    return Icons.error_rounded;
  }
}

/// AnimatedBuilder is a replacement for AnimatedWidget that takes a builder
class AnimatedBuilder extends AnimatedWidget {
  final Widget Function(BuildContext context, Widget? child) builder;
  final Widget? child;

  const AnimatedBuilder({
    super.key,
    required super.listenable,
    required this.builder,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return builder(context, child);
  }
}

// ─────────────────────────────────────────────
// NAMER PAGE — shown after OTP verification
// ─────────────────────────────────────────────

class NamerPage extends StatefulWidget {
  @override
  State<NamerPage> createState() => _NamerPageState();
}

class _NamerPageState extends State<NamerPage> with TickerProviderStateMixin {
  WordPair _currentWord = WordPair.random();
  final List<WordPair> _favorites = [];
  final List<WordPair> _history = [];

  late AnimationController _cardController;
  late Animation<double> _cardScale;
  late Animation<double> _cardOpacity;

  @override
  void initState() {
    super.initState();
    _cardController = AnimationController(
      duration: Duration(milliseconds: 400),
      vsync: this,
    );
    _cardScale = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _cardController, curve: Curves.easeOutBack),
    );
    _cardOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _cardController, curve: Curves.easeOut),
    );
    _cardController.forward();
  }

  @override
  void dispose() {
    _cardController.dispose();
    super.dispose();
  }

  void _getNext() {
    _history.insert(0, _currentWord);
    _cardController.reset();
    setState(() {
      _currentWord = WordPair.random();
    });
    _cardController.forward();
  }

  void _toggleFavorite() {
    setState(() {
      if (_favorites.contains(_currentWord)) {
        _favorites.remove(_currentWord);
      } else {
        _favorites.add(_currentWord);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isFav = _favorites.contains(_currentWord);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0F0C29),
              Color(0xFF302B63),
              Color(0xFF24243E),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // App bar
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.auto_awesome,
                          color: Color(0xFF667EEA), size: 22),
                    ),
                    SizedBox(width: 14),
                    Text(
                      'Name Generator',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Spacer(),
                    GestureDetector(
                      onTap: () => _showFavorites(context),
                      child: Container(
                        padding:
                            EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: Color(0xFF667EEA).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Color(0xFF667EEA).withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.favorite_rounded,
                                color: Color(0xFFFF6B9D), size: 16),
                            SizedBox(width: 6),
                            Text(
                              '${_favorites.length}',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedBuilder(
                          listenable: _cardController,
                          builder: (context, child) {
                            return Transform.scale(
                              scale: _cardScale.value,
                              child: Opacity(
                                opacity: _cardOpacity.value,
                                child: _buildWordCard(isFav),
                              ),
                            );
                          },
                        ),
                        SizedBox(height: 40),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildActionButton(
                              icon: isFav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: Color(0xFFFF6B9D),
                              label: isFav ? 'Liked' : 'Like',
                              onTap: _toggleFavorite,
                            ),
                            SizedBox(width: 20),
                            _buildNextButton(),
                          ],
                        ),
                        SizedBox(height: 40),
                        if (_history.isNotEmpty) _buildHistory(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWordCard(bool isFav) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(maxWidth: 400),
      padding: EdgeInsets.symmetric(vertical: 48, horizontal: 32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.1),
            Colors.white.withOpacity(0.04),
          ],
        ),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF667EEA).withOpacity(0.15),
            blurRadius: 40,
            offset: Offset(0, 15),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Color(0xFF667EEA).withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '✨ Your random name',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF667EEA),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(height: 24),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: _currentWord.first,
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w300,
                    color: Colors.white70,
                    letterSpacing: 1,
                  ),
                ),
                TextSpan(
                  text: _currentWord.second,
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
          if (isFav) ...[
            SizedBox(height: 12),
            Icon(Icons.favorite_rounded, color: Color(0xFFFF6B9D), size: 20),
          ],
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNextButton() {
    return GestureDetector(
      onTap: _getNext,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 32, vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Color(0xFF667EEA).withOpacity(0.35),
              blurRadius: 15,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Text(
              'Next',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 14,
                letterSpacing: 0.5,
              ),
            ),
            SizedBox(width: 8),
            Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildHistory() {
    return Column(
      children: [
        Text(
          'RECENT',
          style: TextStyle(
            color: Colors.white30,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
          ),
        ),
        SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: _history.take(8).map((word) {
            final isLiked = _favorites.contains(word);
            return Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isLiked) ...[
                    Icon(Icons.favorite_rounded,
                        color: Color(0xFFFF6B9D), size: 12),
                    SizedBox(width: 4),
                  ],
                  Text(
                    word.asLowerCase,
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  void _showFavorites(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: Color(0xFF1A1A2E),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(20),
                child: Row(
                  children: [
                    Icon(Icons.favorite_rounded,
                        color: Color(0xFFFF6B9D), size: 22),
                    SizedBox(width: 10),
                    Text(
                      'Favorites',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Spacer(),
                    Text(
                      '${_favorites.length} saved',
                      style: TextStyle(color: Colors.white38, fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (_favorites.isEmpty)
                Padding(
                  padding: EdgeInsets.all(40),
                  child: Column(
                    children: [
                      Icon(Icons.favorite_border_rounded,
                          color: Colors.white12, size: 48),
                      SizedBox(height: 12),
                      Text(
                        'No favorites yet',
                        style: TextStyle(color: Colors.white30),
                      ),
                    ],
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: 300),
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _favorites.length,
                    itemBuilder: (context, index) {
                      final word = _favorites[index];
                      return Container(
                        margin: EdgeInsets.only(bottom: 8),
                        padding: EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.favorite_rounded,
                                color: Color(0xFFFF6B9D), size: 16),
                            SizedBox(width: 12),
                            Text(
                              word.asPascalCase,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }
}

