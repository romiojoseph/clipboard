import 'package:clipboard/services/content_detector_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ContentDetectorService.detectLanguage', () {
    test('does not classify markdown prose mentioning code as Python', () {
      const response = '''
## Summary

Here is how the **importer** behaves when you run it.

- The line `print("hello")` is only an example.
- Use `self.value` inside methods, not at the top level.
- Run the export from the settings page.

print("not an actual snippet")
import os
''';
      expect(ContentDetectorService.detectLanguage(response), 'markdown');
      expect(ContentDetectorService.isCode(response), isFalse);
      expect(ContentDetectorService.detectTags(response), isNot(contains('Code')));
    });

    test('does not classify prose with import/from sentences as Python', () {
      const response =
          'Please import the data from the CSV file and print the result.';
      expect(ContentDetectorService.detectLanguage(response), 'plaintext');
    });

    test('still detects real Python code', () {
      const code = '''
def greet(name):
    print(f"Hello {name}")

if __name__ == "__main__":
    greet("Ada")
''';
      expect(ContentDetectorService.detectLanguage(code), 'python');
      expect(ContentDetectorService.isCode(code), isTrue);
    });

    test('treats fenced code documentation as markdown', () {
      const doc = '''
# Usage

Run the helper:

```python
def greet(name):
    print(name)
```

Then check the output.
''';
      expect(ContentDetectorService.detectLanguage(doc), 'markdown');
      expect(ContentDetectorService.isCode(doc), isFalse);
    });

    test('keeps plain text as plain text', () {
      expect(
        ContentDetectorService.detectLanguage('just a normal note'),
        'plaintext',
      );
    });
  });
}
