# Blog Post 2: XRQR Backend

**Author:** Sergiu-Ionut Chirap (Taggerkov)
**Date:** November 2026

XRQR is a protocol built on standard QR codes for XR devices. A code carries only an id, which the
viewer resolves through its trusted resolvers to a signed 3D model. This post covers its backend,
built in Rust.

## The problem

The AR project places QR codes on store pages, and the viewer scans a code and shows the object. Yet
I realised that QR codes can do more than that. They can be physical signals left in the world for
XR devices to pick up when needed, the way traffic signs carry information for people.

The common approach prints an HTTPS URL to a model. Such a code trusts whichever host it names, so
the printed code itself is the channel a man in the middle attacks. Whoever prints or replaces it
stands between the publisher and the viewer and can point it at their own server, and nothing ties
the model to its publisher. XRQR prints an id instead, for the reasons below.

## Design decisions

### Id-Only Codes

A code reads `XRQR:` and 26 characters, a 128-bit UUID (version 8) in Crockford base32.

| `XRQR:` | `00001` | `JC6TDGVNV34XRA2CW6FBW` |
|:---:|:---:|:---:|
| scheme | publisher number<br>23 bits | random: 99 bits<br>UUID version and variant: 6 bits |

*The water bottle's code from the proof of concept. Every id of a publisher starts with the same
five symbols.*

The code carries no domain, URL or version. A printed code stays in use for years, and a URL would
tie every print to one domain. An id remains valid when the hosting changes and always refers to the
latest version, so a model can be corrected without reprinting. The 31 characters use the QR
alphanumeric mode and fit a version 2 symbol (25 × 25 modules) at error correction level M.

### Trusted Resolver Lists

A resolver turns an id into a model, and trust follows the model of Linux package managers. The
viewer ships a list of trusted resolvers, each with its public keys, and the user can import more.
No single operator is required, and a resolver is trusted only through that list, so a code cannot
add one.

```mermaid
sequenceDiagram
    autonumber
    actor U as User
    participant V as Viewer (XRQR client)
    participant A as Resolver A
    participant B as Resolver B

    U->>V: Scan code
    Note over V: Read XRQR:id, decode id to canonical form
    par Ask every trusted resolver
        V->>A: GET base/id/meta
        A-->>V: Signed metadata
    and
        V->>B: GET base/id/meta
        B-->>V: 404, no answer
    end
    Note over V: Verify Ed25519 signature with the entry's key<br/>id and publisher number match<br/>version not below the last seen
    opt Several resolvers answer
        V->>U: Choose resolver and publisher
    end
    V->>U: Preview: title, thumbnail, size, publisher
    U->>V: Place it
    V->>A: GET base/id/v/version
    A-->>V: .glb bytes
    Note over V: Length equals bytes, SHA-256 equals sha256
    alt Every check passes
        V->>U: Model placed at real size
    else Any check fails
        V->>U: Refused, nothing loaded
    end
```

*The recommended scan flow. `par`: resolvers asked at the same time. `opt`: only when several
answer. `alt`: one outcome or the other.*

### Signed Metadata

Each metadata document is signed with Ed25519 over its canonical JSON form (JCS) and states the
model's size and SHA-256 hash, so the signature also covers the model, and a replaced code or an
altered download fails verification. Verification is strict, with one accepted spelling per value,
so implementations in different languages reach the same result. TLS key pinning is not used, since
it fails behind a CDN and on certificate rotation and says nothing about cached bytes.

```mermaid
flowchart LR
    Pub([Publisher]) -->|token| A{Approved?}
    A -->|no| X[401 or 403]
    A -->|yes| V[Conversion]
    O([Operator]) -->|xrqr-static manifest| V
    V --> S[(New version stored<br/>bytes and sha256)]
    S -->|xrqr qr| Q([XRQR:id code])
    S --> M[Metadata signed<br/>Ed25519 over JCS]
    Key[(Resolver key)] --> M
    M --> R[Served by the resolver<br/>or as static files]
    Key -. public key .-> E[Resolver entry]
    E -. imported .-> L[Viewer's trusted list]
```

*Trust. Only approved publishers reach the conversion, every stored version is hashed and signed,
and the viewer trusts the key through the resolver's entry.*

### Static Resolvers

The protocol needs only two link types per id, the model and its metadata, and no required headers,
which any static HTTPS host can serve. Since signatures carry no timestamps, a whole resolver can be
generated ahead of time as signed files. The proof of concept is such a resolver on GitLab Pages,
usable without a running server, and its codes, with their model and metadata links, can be scanned
from its test page.

### Resolver Guarantees

Publishers upload any valid glTF 2.0 asset, and the resolver serves exactly the bytes it converted
and stored, never a redirect. The hash therefore describes what is served, no link depends on a
publisher's own host, and validation happens once, before anything is served. Only approved
publishers upload, so a replaced code can only lead to another approved publisher's model. Every
upload is a new version, and after a takedown the code refers to the newest version still
available.

```mermaid
flowchart LR
    P([Approved publisher]) -->|xrqr upload| G{Valid glTF 2.0?}
    G -->|no| E1[422]
    G -->|yes| C[Convert to the profile<br/>one .glb, resources embedded]
    C -->|cannot convert| E1
    C --> K{Within max_bytes?}
    K -->|no| E2[413]
    K -->|yes| H[Compute bytes, sha256,<br/>dimensions, thumbnail]
```

*Conversion. A valid glTF 2.0 upload becomes one `.glb` within the profile and the size cap.*

## The criteria behind the decisions

The first criterion is scope. With one known client, the viewer and its own scanner, XRQR needs none
of the browser, camera app or USDZ layers the precedents carry. Beyond that, I read each decision
through MSC, a lens of my own that names six qualities without ranking them. Four of them account
for most of XRQR's decisions:

- **Survivability**: codes remain valid when domains, servers or operators change (id-only codes,
  trusted lists, static resolvers).
- **Correctness**: the viewer shows exactly what the publisher intended (signatures, strict checks,
  validated bytes).
- **Minimalism**: two link types, one verification path for static and live resolvers.
- **Consistency**: one core library read by the resolver, the CLI and the static builder.

The other two carry fewer decisions in a protocol with one client and a fixed set of links.
**Customisability** appears where a publisher can run a static resolver of their own and where
optional glTF extensions are kept. **Scalability** has no decision of its own yet.

## How it is built

A Rust workspace with one crate per role, around a core of pure functions with no I/O, plus
language-neutral test vectors so any client can check itself. Each of the specification's 134
requirements is linked to its tests, and every converted model in the suite passes the Khronos glTF
Validator in CI.

The project's viewer carries a second implementation of the client protocol, in C#. It runs the same
conformance vectors, verifies Ed25519 strictly over BouncyCastle, and follows the scan flow above,
with every trusted resolver asked in parallel, the pinned model fetched and checked against its
metadata, and only verified bytes passed to glTFast.

## Status

The specification is at draft 0.7, and the backend stands as a proof of concept, with a live
resolver behind its test page. One item is open, aligning the
model profile with what glTFast, the viewer's glTF loader, reads. The specification and the code are
in the XRQR repository.

## External Links

- XRQR Repo: <https://gitlab.com/taggerkov/XRQR>
- XRQR Pages: <https://xrqr-d3574c.gitlab.io/>
