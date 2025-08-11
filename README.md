# POS Mobile Flutter Application

🚀 **Enterprise POS Mobile Companion App** - A professional Flutter mobile application with agent-based architecture for inventory management and sales operations.

## 📱 Overview

This is a comprehensive Point of Sale (POS) mobile application built with Flutter, designed as a companion app to existing desktop POS systems. It enables businesses to manage inventory, track purchases, and perform sales operations on mobile devices.

### Key Features

- 🏗️ **Agent-Based Architecture** - Modular, scalable design with specialized agents
- 🔐 **Authentication & Licensing** - Secure login with device-based licensing
- 📦 **Inventory Management** - Stock counting with dual-unit system
- 🛒 **Purchase Tracking** - Record and manage purchase bills
- 📊 **Real-time Sync** - Synchronization with SQL Server database
- 📱 **Responsive Design** - Optimized for phones and tablets
- 🌙 **Dark Mode Support** - Light and dark themes
- 📶 **Offline Capability** - Full functionality without network

## 🏛️ Architecture

The application uses an **Agent-Based Architecture** where specialized agents handle specific domains:

```
├── Master Orchestrator Agent (Central Coordinator)
├── SQL Server Network Manager Agent
├── Authentication & License Manager Agent
├── Product Data Agent
├── Barcode Scanner Agent
├── Inventory Management Agent
├── Data Persistence Agent
├── Network Monitoring Agent
└── Error Handling Agent
```

### Project Structure

```
pos_mobile/
├── lib/
│   ├── core/
│   │   ├── agents/          # Agent implementations
│   │   ├── interfaces/      # Core interfaces
│   │   ├── services/        # Core services
│   │   └── utils/          # Utilities
│   ├── data/
│   │   └── models/         # Data models
│   ├── presentation/
│   │   ├── screens/        # UI screens
│   │   └── widgets/        # Reusable widgets
│   └── config/            # Configuration
├── assets/                # Images, icons, animations
└── test/                 # Test files
```

## 🚀 Getting Started

### Prerequisites

- Flutter SDK (^3.8.1)
- Dart SDK
- Android Studio / Xcode
- Git

### Installation

1. **Clone the repository**
```bash
git clone https://github.com/a7mdelbanna/pos-mobile-flutter.git
cd pos-mobile-flutter
```

2. **Install dependencies**
```bash
flutter pub get
```

3. **Run the application**
```bash
# For iOS
flutter run -d ios

# For Android
flutter run -d android

# For Web
flutter run -d chrome
```

## 🔧 Configuration

### Database Configuration

Update the database configuration in `lib/core/services/database_service.dart`:

```dart
final config = DatabaseConfig(
  serverUrl: 'https://your-api-server.com',
  database: 'POSDatabase',
  username: 'your_username',
  password: 'your_password',
);
```

### Environment Setup

Create a `.env` file in the project root:

```env
API_BASE_URL=https://your-api-server.com
DATABASE_NAME=POSDatabase
ENABLE_LOGGING=true
```

## 📱 Screens

### Implemented Screens

1. **Splash Screen** - Animated logo with initialization
2. **Login Screen** - Authentication with biometric support
3. **Home Screen** - Grid layout with navigation options
4. **Audit Count** - Stock counting and inventory management
5. **Purchase Bill** - Record purchase transactions
6. **Settings** - App configuration and preferences

## 🛠️ Technologies

- **Flutter** - Cross-platform framework
- **BLoC Pattern** - State management
- **GetIt** - Dependency injection
- **SQLite** - Local data storage
- **Dio** - Network requests
- **Hive** - Key-value storage
- **Mobile Scanner** - Barcode scanning

## 📦 Dependencies

Key packages used in this project:

```yaml
dependencies:
  flutter_bloc: ^8.1.3
  get_it: ^7.6.0
  dio: ^5.3.0
  sqflite: ^2.3.0
  hive_flutter: ^1.1.0
  mobile_scanner: ^3.4.0
  flutter_secure_storage: ^9.0.0
  connectivity_plus: ^5.0.1
  responsive_framework: ^1.1.0
  flutter_animate: ^4.2.0
```

## 🧪 Testing

Run tests using:

```bash
# Unit tests
flutter test

# Integration tests
flutter test integration_test

# Test coverage
flutter test --coverage
```

## 🔐 Security Features

- **Password Hashing** - PBKDF2 with salt
- **JWT Tokens** - Secure session management
- **Biometric Authentication** - Fingerprint/Face ID
- **Device Binding** - License tied to device
- **Secure Storage** - Encrypted credential storage
- **Input Validation** - SQL injection prevention

## 📊 Performance

- **60fps Animations** - Smooth UI transitions
- **Lazy Loading** - Efficient resource management
- **Connection Pooling** - Optimized database connections
- **Caching** - Local data caching for offline mode
- **Code Splitting** - Reduced initial load time

## 🤝 Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 👥 Team

- **Development** - Ahmed El Banna
- **Architecture** - Agent-based design with Claude Code
- **UI/UX** - Material 3 design system

## 📞 Support

For support, email support@yourcompany.com or open an issue in the GitHub repository.

## 🚧 Roadmap

- [ ] Complete remaining agents implementation
- [ ] Add more report types
- [ ] Implement push notifications
- [ ] Add multi-language support
- [ ] Enhance offline sync capabilities
- [ ] Add data export features
- [ ] Implement advanced analytics

## 🙏 Acknowledgments

- Flutter team for the amazing framework
- Material Design team for design guidelines
- Open source community for the packages

---

**Built with ❤️ using Flutter and Claude Code**

🤖 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>