# 0004. Check sign-in tokens with Supabase's public signing keys

- Status: Superseded by [0006](0006-firebase-replaces-supabase.md). The API now checks Firebase ID tokens.
- Date: 2026-12-29

## Problem

When the app calls our API, it sends the user's Supabase access token (a JWT). The API must confirm the token is genuine, current and for a signed-in user, without trusting anything the client says.

## Options

1. **Shared secret (HS256).** The API holds the project's JWT secret and checks signatures with it. Anyone with the secret can mint tokens for any user, so it must never leak. Supabase calls this the legacy system and strongly recommends against checking these tokens in your own code.
2. **Ask Supabase Auth on every request.** Always correct, but adds a network call and a dependency to every request.
3. **Asymmetric signing keys (ES256 or RS256) checked against the public key list (JWKS).** The API holds no secret; public keys are fetched from `https://<project>.supabase.co/auth/v1/.well-known/jwks.json` and cached briefly.

## Decision

Option 3, in `services/api/app/auth.py`. A token is accepted only if:

- its algorithm is ES256 or RS256 (HS256 and unsigned tokens are refused before anything else);
- its key id matches a key in the project's JWKS;
- its issuer is `https://<project>.supabase.co/auth/v1` and its audience is `authenticated`;
- it has `exp`, `iat`, `sub`, `aud` and `iss`, it hasn't expired (30 seconds' leeway for clock drift), and its role is `authenticated`.

The key list is cached for at most 10 minutes (default 5). Supabase's edge caches it for 10 minutes and asks apps not to cache longer, so that revoking a key takes effect. Reasons for a refusal are logged but never shown to the caller.

Source: Supabase docs, "JSON Web Token (JWT)" and "JWT Signing Keys" (checked 29 Dec 2026).

## Why it fits Purports

No secret to store or leak on a free-tier host, and no extra network call per request. Supabase recommends this approach for new projects.

## Think again when

The project must stay on the legacy JWT secret, or a token has to be revocable instantly. In that case, check the specific route with Supabase Auth (option 2).
