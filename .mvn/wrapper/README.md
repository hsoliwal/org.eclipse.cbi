<!-- SPDX-License-Identifier: Apache-2.0 -->
# Maven wrapper property tests

The Unix launcher reads the last property even when its value has no trailing newline.
Wrapper 3.4.0 uses a single loop for the distribution URL and optional checksums.
When the same key appears twice, the last value wins. The earlier launcher used
two different loops and read a separate wrapper URL.

Run both checks from the project root.

```sh
sh .mvn/wrapper/test-properties.sh bash
sh .mvn/wrapper/test-properties.sh dash
```

The test copies the launcher into a temporary project. A local Java stand-in checks
the installer arguments and creates a temporary Maven command to check argument
forwarding. Each case starts without a distribution cache. The suite covers LF,
CRLF, missing final newline, duplicate and absent keys, an escaped URL, wrapper
checksum acceptance and rejection, and forwarding both distribution checksums.

No network connection or Maven distribution is needed. These checks cover the
Unix launcher. They do not execute the actual installer or the Windows launcher.
