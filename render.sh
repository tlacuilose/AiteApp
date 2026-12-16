set -eu
cd "$(dirname "$0")"
mkdir -p .build Previews
swiftc -module-cache-path .build/cache Sources/CanopyKit/*.swift Preview.swift -o .build/render
.build/render
