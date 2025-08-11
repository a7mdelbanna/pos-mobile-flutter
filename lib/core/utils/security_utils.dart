import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'dart:io' show Platform;
import 'package:logger/logger.dart';

/// Security utilities for authentication and encryption
class SecurityUtils {
  static final Logger _logger = Logger();
  static const int _saltLength = 32;
  static const int _keyLength = 64;
  static const int _iterations = 10000;

  /// Generates a cryptographically secure random salt
  static String generateSalt([int length = _saltLength]) {
    final random = Random.secure();
    final bytes = Uint8List(length);
    for (int i = 0; i < length; i++) {
      bytes[i] = random.nextInt(256);
    }
    return base64Encode(bytes);
  }

  /// Hashes a password with a salt using PBKDF2
  static String hashPassword(String password, String salt) {
    try {
      final saltBytes = base64Decode(salt);
      final passwordBytes = utf8.encode(password);
      
      // PBKDF2 implementation
      final key = _pbkdf2(passwordBytes, saltBytes, _iterations, _keyLength);
      return base64Encode(key);
    } catch (e) {
      _logger.e('Error hashing password: $e');
      throw SecurityException('Failed to hash password');
    }
  }

  /// Verifies a password against a hash and salt
  static bool verifyPassword(String password, String hash, String salt) {
    try {
      final computedHash = hashPassword(password, salt);
      return _constantTimeCompare(hash, computedHash);
    } catch (e) {
      _logger.e('Error verifying password: $e');
      return false;
    }
  }

  /// Generates a secure random token
  static String generateToken([int length = 32]) {
    final random = Random.secure();
    final bytes = Uint8List(length);
    for (int i = 0; i < length; i++) {
      bytes[i] = random.nextInt(256);
    }
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// Generates a JWT-like structure (simplified)
  static String generateJWT(Map<String, dynamic> payload, String secret) {
    final header = {
      'typ': 'JWT',
      'alg': 'HS256',
    };

    final encodedHeader = base64Url.encode(utf8.encode(jsonEncode(header))).replaceAll('=', '');
    final encodedPayload = base64Url.encode(utf8.encode(jsonEncode(payload))).replaceAll('=', '');
    
    final signature = _generateHmacSignature('$encodedHeader.$encodedPayload', secret);
    
    return '$encodedHeader.$encodedPayload.$signature';
  }

  /// Validates a JWT token (simplified)
  static Map<String, dynamic>? validateJWT(String token, String secret) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;

      final header = jsonDecode(utf8.decode(base64Url.decode(_padBase64(parts[0])))) as Map<String, dynamic>;
      final payload = jsonDecode(utf8.decode(base64Url.decode(_padBase64(parts[1])))) as Map<String, dynamic>;
      final signature = parts[2];

      // Verify signature
      final expectedSignature = _generateHmacSignature('${parts[0]}.${parts[1]}', secret);
      if (!_constantTimeCompare(signature, expectedSignature)) {
        return null;
      }

      // Check expiration
      if (payload.containsKey('exp')) {
        final exp = payload['exp'] as int;
        if (DateTime.now().millisecondsSinceEpoch ~/ 1000 >= exp) {
          return null; // Token expired
        }
      }

      return payload;
    } catch (e) {
      _logger.e('Error validating JWT: $e');
      return null;
    }
  }

  /// Generates a unique device fingerprint
  static Future<String> generateDeviceFingerprint() async {
    try {
      final deviceInfo = DeviceInfoPlugin();
      String fingerprint = '';

      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        fingerprint = _generateFingerprint([
          androidInfo.id,
          androidInfo.model,
          androidInfo.manufacturer,
          androidInfo.device,
          androidInfo.hardware,
          androidInfo.bootloader,
        ]);
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        fingerprint = _generateFingerprint([
          iosInfo.identifierForVendor ?? 'unknown',
          iosInfo.model,
          iosInfo.systemName,
          iosInfo.systemVersion,
        ]);
      } else {
        // Fallback for other platforms
        fingerprint = _generateFingerprint([
          Platform.operatingSystem,
          Platform.operatingSystemVersion,
        ]);
      }

      return fingerprint;
    } catch (e) {
      _logger.e('Error generating device fingerprint: $e');
      // Fallback to a random identifier
      return generateToken(16);
    }
  }

  /// Encrypts data using AES (simplified implementation)
  static String encryptData(String data, String key) {
    try {
      // This is a simplified encryption - in production, use a proper AES implementation
      final keyBytes = utf8.encode(key).take(32).toList();
      final dataBytes = utf8.encode(data);
      final encrypted = <int>[];
      
      for (int i = 0; i < dataBytes.length; i++) {
        encrypted.add(dataBytes[i] ^ keyBytes[i % keyBytes.length]);
      }
      
      return base64Encode(encrypted);
    } catch (e) {
      _logger.e('Error encrypting data: $e');
      throw SecurityException('Failed to encrypt data');
    }
  }

  /// Decrypts data using AES (simplified implementation)
  static String decryptData(String encryptedData, String key) {
    try {
      final keyBytes = utf8.encode(key).take(32).toList();
      final encryptedBytes = base64Decode(encryptedData);
      final decrypted = <int>[];
      
      for (int i = 0; i < encryptedBytes.length; i++) {
        decrypted.add(encryptedBytes[i] ^ keyBytes[i % keyBytes.length]);
      }
      
      return utf8.decode(decrypted);
    } catch (e) {
      _logger.e('Error decrypting data: $e');
      throw SecurityException('Failed to decrypt data');
    }
  }

  /// Validates password strength
  static PasswordStrength checkPasswordStrength(String password) {
    int score = 0;
    final feedback = <String>[];

    // Length check
    if (password.length >= 8) {
      score += 1;
    } else {
      feedback.add('Password should be at least 8 characters long');
    }

    if (password.length >= 12) {
      score += 1;
    }

    // Character variety checks
    if (RegExp(r'[a-z]').hasMatch(password)) {
      score += 1;
    } else {
      feedback.add('Password should contain lowercase letters');
    }

    if (RegExp(r'[A-Z]').hasMatch(password)) {
      score += 1;
    } else {
      feedback.add('Password should contain uppercase letters');
    }

    if (RegExp(r'[0-9]').hasMatch(password)) {
      score += 1;
    } else {
      feedback.add('Password should contain numbers');
    }

    if (RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(password)) {
      score += 1;
    } else {
      feedback.add('Password should contain special characters');
    }

    // Common patterns check
    if (!_hasCommonPatterns(password)) {
      score += 1;
    } else {
      feedback.add('Password contains common patterns');
    }

    final strength = score >= 6
        ? PasswordStrength.strong
        : score >= 4
            ? PasswordStrength.medium
            : score >= 2
                ? PasswordStrength.weak
                : PasswordStrength.veryWeak;

    return PasswordStrength._(strength, score, feedback);
  }

  /// Sanitizes input to prevent injection attacks
  static String sanitizeInput(String input) {
    return input
        .replaceAll(RegExp(r'[<>"\';]'), '')
        .replaceAll(RegExp(r'--'), '')
        .replaceAll(RegExp(r'/\*|\*/'), '')
        .trim();
  }

  /// Validates email format
  static bool isValidEmail(String email) {
    return RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$').hasMatch(email);
  }

  /// Rate limiting helper - returns true if action is allowed
  static bool checkRateLimit(String identifier, int maxAttempts, Duration window) {
    final now = DateTime.now();
    _rateLimitData.putIfAbsent(identifier, () => <DateTime>[]);
    
    final attempts = _rateLimitData[identifier]!;
    
    // Remove old attempts outside the window
    attempts.removeWhere((attempt) => now.difference(attempt) > window);
    
    // Check if under limit
    if (attempts.length >= maxAttempts) {
      return false;
    }
    
    // Record this attempt
    attempts.add(now);
    return true;
  }

  /// Clears rate limit data for an identifier
  static void clearRateLimit(String identifier) {
    _rateLimitData.remove(identifier);
  }

  // Private methods

  static final Map<String, List<DateTime>> _rateLimitData = {};

  /// PBKDF2 implementation
  static Uint8List _pbkdf2(List<int> password, List<int> salt, int iterations, int keyLength) {
    final hmac = Hmac(sha256, password);
    final result = <int>[];
    
    for (int i = 1; result.length < keyLength; i++) {
      final block = _pbkdf2Block(hmac, salt, iterations, i);
      result.addAll(block);
    }
    
    return Uint8List.fromList(result.take(keyLength).toList());
  }

  static List<int> _pbkdf2Block(Hmac hmac, List<int> salt, int iterations, int blockIndex) {
    final u = List<int>.from(salt)..addAll(_intToBytes(blockIndex));
    var result = hmac.convert(u).bytes;
    final block = List<int>.from(result);
    
    for (int i = 1; i < iterations; i++) {
      result = hmac.convert(result).bytes;
      for (int j = 0; j < block.length; j++) {
        block[j] ^= result[j];
      }
    }
    
    return block;
  }

  static List<int> _intToBytes(int value) {
    return [
      (value >> 24) & 0xff,
      (value >> 16) & 0xff,
      (value >> 8) & 0xff,
      value & 0xff,
    ];
  }

  /// Constant time string comparison to prevent timing attacks
  static bool _constantTimeCompare(String a, String b) {
    if (a.length != b.length) return false;
    
    int result = 0;
    for (int i = 0; i < a.length; i++) {
      result |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    
    return result == 0;
  }

  /// Generates HMAC signature
  static String _generateHmacSignature(String data, String secret) {
    final hmac = Hmac(sha256, utf8.encode(secret));
    final digest = hmac.convert(utf8.encode(data));
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }

  /// Pads base64 string
  static String _padBase64(String base64) {
    final padding = 4 - (base64.length % 4);
    if (padding != 4) {
      return base64 + ('=' * padding);
    }
    return base64;
  }

  /// Generates fingerprint from device characteristics
  static String _generateFingerprint(List<String> characteristics) {
    final combined = characteristics.where((c) => c.isNotEmpty).join('|');
    final digest = sha256.convert(utf8.encode(combined));
    return digest.toString();
  }

  /// Checks for common password patterns
  static bool _hasCommonPatterns(String password) {
    final commonPatterns = [
      RegExp(r'123456'),
      RegExp(r'password', caseSensitive: false),
      RegExp(r'qwerty', caseSensitive: false),
      RegExp(r'admin', caseSensitive: false),
      RegExp(r'abc123'),
      RegExp(r'(.)\1{2,}'), // Repeated characters
    ];
    
    return commonPatterns.any((pattern) => pattern.hasMatch(password));
  }
}

/// Password strength levels
class PasswordStrength {
  const PasswordStrength._(this.level, this.score, this.feedback);

  final PasswordStrengthLevel level;
  final int score;
  final List<String> feedback;

  static const veryWeak = PasswordStrengthLevel._('Very Weak', 0);
  static const weak = PasswordStrengthLevel._('Weak', 1);
  static const medium = PasswordStrengthLevel._('Medium', 2);
  static const strong = PasswordStrengthLevel._('Strong', 3);

  bool get isAcceptable => level.value >= 2; // Medium or better

  @override
  String toString() => 'PasswordStrength(${level.name}, score: $score)';
}

/// Password strength levels
class PasswordStrengthLevel {
  const PasswordStrengthLevel._(this.name, this.value);

  final String name;
  final int value;
}

/// Security-related exceptions
class SecurityException implements Exception {
  const SecurityException(this.message);
  
  final String message;
  
  @override
  String toString() => 'SecurityException: $message';
}