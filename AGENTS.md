# Notes for AI coding assistants

- The whole app is `index.html` (plain HTML, CSS and JavaScript, no build step or dependencies).
- `mac/App.swift` is a small Mac window around it. Build with `bash mac/build.sh`; the app appears in the project folder.
- Building needs Apple's Command Line Tools (`xcode-select --install`). Ask the user before installing anything.
