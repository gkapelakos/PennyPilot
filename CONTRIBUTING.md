
# Contributing to PennyPilot

Thanks for your interest in contributing to PennyPilot!

Contributions of all kinds are welcome, whether you're fixing a bug, improving an existing feature, or suggesting something new. By participating, you agree to follow the project's code of conduct.

## How to Contribute

### Reporting Bugs

Before opening an issue, check whether it has already been reported.

When submitting a bug report, include:

- A clear, descriptive title.
- Steps to reproduce the issue.
- Relevant examples, links, or code snippets.
- A description of what happened.
- What you expected to happen instead.
- Screenshots, logs, or other relevant details, if applicable.

The more information you provide, the easier it is to investigate and fix the issue.

### Suggesting Improvements

Suggestions for new features and improvements to existing functionality are welcome.

When opening a suggestion, include:

- A clear, descriptive title.
- A description of the proposed change.
- Examples of how it would work, where applicable.
- An explanation of the current behavior and what you'd like to see changed.

### Pull Requests

Before submitting a pull request:

1. Fork the repository and create a branch from `main`.
2. Make your changes.
3. Add or update tests if your changes affect functionality.
4. Update the documentation if you change an API or user-facing behavior.
5. Run the test suite and make sure everything passes.
6. Run the linter and fix any reported issues.
7. Submit your pull request with a clear description of the changes.

Keep pull requests focused. If you're planning a larger change, consider opening an issue first to discuss it.

## Style Guide

### Git Commit Messages

- Use the present tense: `Add feature`, not `Added feature`.
- Use the imperative mood: `Move cursor`, not `Moves cursor`.
- Keep the first line under 72 characters.
- Reference related issues and pull requests in the commit body when relevant.

### Dart

Follow the official [Effective Dart Style Guide](https://dart.dev/guides/language/effective-dart/style).

## Development Setup

### 1. Clone the Repository

```bash
git clone https://github.com/Its-Juice/PennyPilot.git
cd PennyPilot
```

### 2. Install Dependencies

```bash
flutter pub get
```

### 3. Generate Code

Generate the required files for Isar, Riverpod, and other code generators:

```bash
dart run build_runner build --delete-conflicting-outputs
bash tool/generate_isar.sh
```

### 4. Run the App

```bash
flutter run
```

## Localization

PennyPilot uses `flutter_localizations` and `.arb` files for translations.

To add a new language:

1. Create an `app_xx.arb` file in `lib/src/localization/l10n/`, replacing `xx` with the appropriate language code.
2. Copy the keys from `app_en.arb` and provide the translations.
3. Run the localization generator:

```bash
flutter gen-l10n
```

Thanks for helping improve PennyPilot. Contributions are appreciated.
