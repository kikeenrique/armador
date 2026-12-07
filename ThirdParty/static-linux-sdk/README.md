# C libraries of the Static Linux SDK

The two Linux archives hold fully static binaries built with the Swift Static Linux SDK
(`swift-6.4.0-RELEASE_static-linux-0.1.0`). The SDK links its C libraries into those binaries; this folder
holds their licence texts, verbatim from upstream, for the versions the SDK's `sbom.spdx.json` names. All
of the SDK's components are listed, since which of them a given build pulls in is not determined here.
The macOS archive links none of them and does not carry this folder.

The SBOM's Swift components (`swift` 6.4.0-RELEASE and the SDK itself, Apache-2.0) are covered by
`../swift-runtime-LICENSE.txt`.

| Component  | Version     | Licence (SBOM)          | File(s)                                    |
|------------|-------------|-------------------------|--------------------------------------------|
| musl       | 1.2.5       | MIT                     | `musl-LICENSE.txt`                         |
| musl-fts   | 1.2.7       | BSD-3-Clause            | `musl-fts-LICENSE.txt`                     |
| libxml2    | 2.14.5      | MIT                     | `libxml2-LICENSE.txt`                      |
| curl       | 8.15.0      | MIT                     | `curl-LICENSE.txt`                         |
| BoringSSL  | 817ab07 (1) | OpenSSL AND ISC AND MIT | `boringssl-LICENSE.txt`                    |
| zlib       | 1.3.1       | Zlib                    | `zlib-LICENSE.txt`                         |
| bzip2      | 1.0.8 (1)   | bzip2-1.0.6             | `bzip2-LICENSE.txt`                        |
| XZ Utils   | 5.8.1       | 0BSD                    | `xz-LICENSE.txt`, `xz-COPYING.0BSD.txt`    |
| libarchive | 3.8.1       | BSD-2-Clause            | `libarchive-LICENSE.txt`                   |
| mimalloc   | 2.2.4       | MIT                     | `mimalloc-LICENSE.txt`                     |

Sources, one per file, in the order of the table:

- <https://git.musl-libc.org/cgit/musl/plain/COPYRIGHT?h=v1.2.5>
- <https://raw.githubusercontent.com/void-linux/musl-fts/v1.2.7/COPYING>
- <https://raw.githubusercontent.com/GNOME/libxml2/v2.14.5/Copyright>
- <https://raw.githubusercontent.com/curl/curl/curl-8_15_0/COPYING>
- <https://raw.githubusercontent.com/google/boringssl/817ab07ebb53da35afea409ab9328f578492832d/LICENSE>
- <https://raw.githubusercontent.com/madler/zlib/v1.3.1/LICENSE>
- <https://sourceware.org/git/?p=bzip2.git;a=blob_plain;f=LICENSE;hb=refs/tags/bzip2-1.0.8>
- <https://raw.githubusercontent.com/tukaani-project/xz/v5.8.1/COPYING> (`xz-LICENSE.txt`)
- <https://raw.githubusercontent.com/tukaani-project/xz/v5.8.1/COPYING.0BSD> (`xz-COPYING.0BSD.txt`)
- <https://raw.githubusercontent.com/libarchive/libarchive/v3.8.1/COPYING>
- <https://raw.githubusercontent.com/microsoft/mimalloc/v2.2.4/LICENSE>

No separate notice file (NOTICE, NOTICES, THIRD_PARTY_NOTICES) exists in the root of the source tree at the
recorded version for any of the ten components, so nothing is added for them. curl's tree also holds a
`LICENSES/` folder (BSD-3-Clause, BSD-4-Clause-UC, ISC) for individual source files; which of those files
are linked into libcurl was not determined, so all three are included as `curl-LICENSES-<name>.txt`, from
`https://raw.githubusercontent.com/curl/curl/curl-8_15_0/LICENSES/<name>.txt`.

(1) The SBOM gives no version for BoringSSL and bzip2. The versions above are the defaults of
`swift-ci/sdks/static-linux/scripts/fetch-source.sh` in `swiftlang/swift-docker` at commit `ea31a3331d`,
whose other defaults match the SBOM's versions. The BoringSSL text at that commit carries the OpenSSL, ISC
and MIT terms the SBOM declares; later BoringSSL revisions are under Apache-2.0.

Refresh this folder by hand when the pinned Static Linux SDK changes: `mise run third-party` leaves it as
it is, and the files are kept byte for byte as fetched.
