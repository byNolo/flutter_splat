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
  `io.github.xget7:splatkit-android:0.1.0-beta.4`. Its native binaries and SDK source
  are not vendored here. See the [pinned upstream license](https://github.com/Xget7/splatkit/blob/v0.1.0-beta.4/LICENSE).
- **Benchmark scene:** downloaded separately for local experiments. It is not
  distributed under the project's MIT license. Its binary and screenshots are
  excluded; see [provenance and the unresolved license labels](feasibility/scenes/README.md).

Build-time and scene-preparation dependencies remain subject to their own licenses.
