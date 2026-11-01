---
name: bcp14
description: >
    Use when writing, reviewing, or interpreting normative text that
    uses requirement key words (MUST, MUST NOT, REQUIRED, SHALL, SHALL
    NOT, SHOULD, SHOULD NOT, RECOMMENDED, NOT RECOMMENDED, MAY,
    OPTIONAL) -- specifications, Requests for Comments (RFCs),
    CLAUDE.md files, skills, agent definitions, or policies. TRIGGER
    when a document contains the BCP 14 key-word boilerplate ("The key
    words ... are to be interpreted as described in BCP 14 [RFC2119]
    [RFC8174]"), when it otherwise cites BCP 14, RFC 2119, or RFC
    8174, or when a citation of their exact wording or section numbers
    is needed.
---

# BCP 14 (RFC 2119 and RFC 8174)

## Overview

BCP 14 (Best Current Practice 14) is RFC (Request for Comments) 2119 as
updated by RFC 8174: the RFC 8174 header reads "Updates: 2119" and its
section 1 says "This document is part of BCP 14." Together they fix the
meaning of eleven requirement key words. Quotes below are verbatim;
cite them with the RFC and section number.

Full texts: rfc2119.txt and rfc8174.txt in this directory; the
[RFC2119] and [RFC8174] tags in the boilerplate refer to them, so
documents need no link to these files. Sources:
<https://www.rfc-editor.org/rfc/rfc2119>,
<https://www.rfc-editor.org/rfc/rfc8174>.

## Key Words (RFC 2119)

- **MUST, REQUIRED, SHALL** (section 1): "an absolute requirement of
  the specification".
- **MUST NOT, SHALL NOT** (section 2): "an absolute prohibition of the
  specification".
- **SHOULD, RECOMMENDED** (section 3): "there may exist valid reasons
  in particular circumstances to ignore a particular item, but the full
  implications must be understood and carefully weighed before choosing
  a different course".
- **SHOULD NOT, NOT RECOMMENDED** (section 4): "there may exist valid
  reasons in particular circumstances when the particular behavior is
  acceptable or even useful, but the full implications should be
  understood and the case carefully weighed before implementing any
  behavior described with this label".
- **MAY, OPTIONAL** (section 5): "an item is truly optional".

## Rules

- **Case (RFC 8174 section 2):** "The words have the meanings specified
  herein only when they are in all capitals." "When these words are not
  capitalized, they have their normal English meanings and are not
  affected by this document."
- **Optional (RFC 8174 section 2):** "normative text does not require
  the use of these key words."
- **Sparing use (RFC 2119 section 6):** "they MUST only be used where it
  is actually required for interoperation or to limit behavior which has
  potential for causing harm". They "must not be used to try to impose a
  particular method on implementors where the method is not required for
  interoperability."
- **MAY interoperability (RFC 2119 section 5):** an implementation
  without an option "MUST be prepared to interoperate with another
  implementation which does include the option, though perhaps with
  reduced functionality." One with the option "MUST be prepared to
  interoperate with another implementation which does not include the
  option (except, of course, for the feature the option provides.)"
- **Security (RFC 2119 section 7):** "Document authors should take the
  time to elaborate the security implications of not following
  recommendations or requirements".

## Boilerplate (RFC 8174 section 2)

> The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT",
> "SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and
> "OPTIONAL" in this document are to be interpreted as described in
> BCP 14 [RFC2119] [RFC8174] when, and only when, they appear in all
> capitals, as shown here.

## Common Mistakes

| Mistake                                      | Fix                                                                 | Basis                  |
|----------------------------------------------|---------------------------------------------------------------------|------------------------|
| Lowercase or title case for a requirement    | Not a key word; write it in all capitals.                           | RFC 8174 section 2     |
| "MUST ALWAYS", "SHALL NEVER"                 | ALWAYS and NEVER are not key words. Write MUST, MUST NOT/SHALL NOT. | RFC 2119 sections 1-5  |
| Copying the RFC 2119 boilerplate             | It omits NOT RECOMMENDED and the all-capitals clause; use RFC 8174. | RFC 2119 Abstract      |
| Key words on every sentence                  | Reserve them for interoperation or harm.                            | RFC 2119 section 6     |
