# Third-party components

The project's MIT license does not replace the licenses of third-party components.

- **Gradle wrapper:** generated wrapper scripts/JAR, Apache License 2.0. The
  [license](third_party/gradle/LICENSE) is retained here. The wrapper downloads
  Gradle; the Gradle distribution is not
  vendored in this repository. See [Gradle](https://github.com/gradle/gradle).
- **Flutter-generated application scaffold:** Flutter's BSD 3-Clause license is
  retained in [third_party/flutter/LICENSE](third_party/flutter/LICENSE).
  See [Flutter](https://github.com/flutter/flutter).
- **SplatKit:** MIT-licensed dependency resolved from Maven Central at
  `io.github.xget7:splatkit-android:0.1.0-beta.4` and SwiftPM at
  [`splatkit-ios 0.1.0-beta.4`](https://github.com/Xget7/splatkit-ios/releases/tag/v0.1.0-beta.4).
  See the [pinned upstream license](https://github.com/Xget7/splatkit/blob/v0.1.0-beta.4/LICENSE).
- **Scene assets:** see the [CC BY 4.0 Residence credit and preparation notice](feasibility/evidence/residence-preparation/README.md)
  and [legacy Apartment provenance](feasibility/scenes/README.md). Scene binaries
  and screenshots are excluded from the repository.

Build-time and scene-preparation dependencies remain subject to their own licenses.
