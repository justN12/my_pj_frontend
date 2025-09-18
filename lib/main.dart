import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'screens/home_restaurants.dart';
import 'screens/home_organization.dart';
import 'screens/register_restaurants.dart';
import 'package:geolocator/geolocator.dart';
import 'screens/restaurant_login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FoodCycle',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF7043),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: 'Kanit',
        textTheme: const TextTheme(
          displayLarge: TextStyle(
            fontFamily: 'Kanit',
            letterSpacing: 2.0,
            fontWeight: FontWeight.w600,
            shadows: [
              Shadow(
                offset: Offset(0, 2),
                blurRadius: 4,
                color: Color(0x29000000),
              ),
            ],
          ),
          bodyLarge: TextStyle(
            fontFamily: 'Kanit',
            letterSpacing: 0.8,
            fontWeight: FontWeight.w400,
            height: 1.5,
          ),
          labelLarge: TextStyle(
            fontFamily: 'Kanit',
            letterSpacing: 1.0,
            fontWeight: FontWeight.w500,
            height: 1.2,
          ),
        ),
      ),
      home: const SplashScreen(),
      routes: {
        '/restaurant-login': (context) => const RestaurantLoginScreen(),
        '/login': (context) => const LoginScreen(),
        '/register-restaurant': (context) => const RegisterRestaurantScreen(),
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _progressController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _progressAnimation;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );

    _progressController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.8, curve: Curves.easeIn),
      ),
    );

    _scaleAnimation = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.2, 1.0, curve: Curves.easeOutBack),
      ),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.4, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _progressAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _progressController,
        curve: Curves.easeInOut,
      ),
    );

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(
        parent: _progressController,
        curve: Curves.elasticInOut,
      ),
    );

    _controller.forward();
    _startAutoNavigation();
  }

  Future<void> _startAutoNavigation() async {
    // Start progress animation after main animation completes
    await Future.delayed(const Duration(milliseconds: 1500));
    _progressController.forward();

    // Check login status and navigate after 3 seconds total
    await Future.delayed(const Duration(milliseconds: 1500));
    await _checkLoginStatusAndNavigate();
  }

  Future<void> _checkLoginStatusAndNavigate() async {
    final prefs = await SharedPreferences.getInstance();
    final userType = prefs.getString('user_type');
    final userId = prefs.getString('user_id');
    final email = prefs.getString('email');

    Widget destination;
    if (userType != null && userId != null && email != null) {
      if (userType == 'user') {
        destination = HomeScreen(userId: userId, email: email);
      } else if (userType == 'restaurant') {
        destination = HomeRestaurantScreen(restaurantId: userId, email: email);
      } else if (userType == 'organization') {
        destination =
            HomeOrganizationScreen(organizationId: userId, email: email);
      } else {
        destination = const LoginScreen();
      }
    } else {
      destination = const LoginScreen();
    }

    if (mounted) {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => destination,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: animation,
              child: child,
            );
          },
          transitionDuration: const Duration(milliseconds: 500),
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFFFFFFF),
              Color(0xFFFFF3E0),
              Color(0xFFFFE0B2),
              Color(0xFFFFCC80),
            ],
            stops: [0.0, 0.3, 0.7, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SlideTransition(
              position: _slideAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      const SizedBox(height: 60),
                      // Logo with enhanced animation
                      AnimatedBuilder(
                        animation: _pulseAnimation,
                        builder: (context, child) {
                          return Transform.scale(
                            scale: _pulseAnimation.value,
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(120),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFF7043)
                                        .withOpacity(0.3),
                                    blurRadius: 40,
                                    spreadRadius: 15,
                                    offset: const Offset(0, 10),
                                  ),
                                  BoxShadow(
                                    color: const Color(0xFFFF9100)
                                        .withOpacity(0.2),
                                    blurRadius: 60,
                                    spreadRadius: 25,
                                    offset: const Offset(0, 15),
                                  ),
                                ],
                              ),
                              child: Image.asset(
                                'assets/LLogo.png',
                                width: 240,
                                height: 240,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 50),
                      // Enhanced title with gradient
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFFF3D00),
                            Color(0xFFFF6D00),
                            Color(0xFFFF9100),
                            Color(0xFFFFB74D),
                          ],
                          stops: [0.0, 0.3, 0.7, 1.0],
                        ).createShader(bounds),
                        child: const Text(
                          'FoodCycle',
                          style: TextStyle(
                            fontSize: 50,
                            fontFamily: 'Kanit',
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 6,
                            height: 1.1,
                            shadows: [
                              Shadow(
                                offset: Offset(0, 6),
                                blurRadius: 15,
                                color: Color(0x50000000),
                              ),
                              Shadow(
                                offset: Offset(0, -2),
                                blurRadius: 8,
                                color: Color(0x30FFFFFF),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Subtitle
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: const Text(
                          'แพลตฟอร์มแบ่งปันอาหาร',
                          style: TextStyle(
                            fontSize: 18,
                            fontFamily: 'Kanit',
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF666666),
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      const Spacer(),
                      // Loading section
                      Padding(
                        padding: const EdgeInsets.only(bottom: 80.0),
                        child: Column(
                          children: [
                            // Loading text
                            FadeTransition(
                              opacity: _fadeAnimation,
                              child: const Text(
                                'กำลังโหลด...',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontFamily: 'Kanit',
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF757575),
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                            const SizedBox(height: 25),
                            // Progress bar
                            AnimatedBuilder(
                              animation: _progressAnimation,
                              builder: (context, child) {
                                return Container(
                                  width: 200,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(3),
                                    color: const Color(0xFFE0E0E0),
                                  ),
                                  child: FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: _progressAnimation.value,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(3),
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFFFF7043),
                                            Color(0xFFFF9100),
                                          ],
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0xFFFF7043)
                                                .withOpacity(0.4),
                                            blurRadius: 8,
                                            spreadRadius: 1,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 15),
                            // Loading dots animation
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(3, (index) {
                                return AnimatedBuilder(
                                  animation: _progressController,
                                  builder: (context, child) {
                                    final delay = index *
                                        0.33; // Changed from 0.2 to 0.33 to spread across 3 seconds
                                    final animationValue =
                                        (_progressController.value - delay)
                                            .clamp(0.0, 1.0);
                                    final opacity = (animationValue * 3).clamp(0.0,1.0); 

                                    return Container(
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 4),
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: const Color(0xFFFF7043)
                                            .withOpacity(opacity),
                                      ),
                                    );
                                  },
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
