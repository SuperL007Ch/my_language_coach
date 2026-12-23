# Sign in with ChatGPT integration

This app implements the current locally hosted open-source SIWC flow. The backend creates and persists one opaque `urn:uuid:` host ID, starts OAuth on a loopback callback, and keeps each state, nonce, and PKCE verifier server-side. First sign-in uses `dynamic_agent_client` and the actual `German Learning Coach` agent hint. The callback’s issued client ID is retained and reused on later sign-ins.

The backend validates callback state, exchanges the authorization code with the same redirect URI, verifier, client ID, and resource, verifies the ID-token signature using the JWKS URI from OpenID discovery, and checks issuer, audience, expiry, nonce, not-before, and account identity. Inference is allowed only when the token response grants `chatgpt.tokens.use.direct`. Access and rotating refresh tokens are stored in an owner-only local file. Refresh requests are serialized and replace the saved token set together.

For each correction, the backend discovers the signed-in account’s visible models and uses the first listed model. It sends `instructions`, the submitted German text, `store:false`, and `stream:true` to the public Responses API. It consumes events through `response.completed`, rejects failed, incomplete, or interrupted streams, parses the resulting JSON, and validates every displayed field. It does not use a developer API key or another billing route.

The server binds to `127.0.0.1` and checks exact browser origins plus a custom preflighted request header. The Flutter web client uses only local status, sign-in, correction, and logout endpoints. OAuth callback redirects to the initiating allowed frontend origin. Logout attempts refresh-token revocation before clearing local secrets and reports when remote revocation was not confirmed.

The integration remains subject to OpenAI’s SIWC preview and account/workspace eligibility, model availability, and plan usage. Errors such as usage limits, unsupported capability, ineligible accounts, and temporarily unavailable usage stop the request; there is no paid API fallback. OpenAI may revise preview behavior. The user can manage app limits and credit use in ChatGPT Settings → Usage.

Implementation references:

- [Overview](https://developers.openai.com/siwc/token-sharing-open-source)
- [Registration and sign-in](https://developers.openai.com/siwc/token-sharing-open-source/sign-in)
- [Models and inference](https://developers.openai.com/siwc/token-sharing-open-source/models-and-inference)
- [Preview limitations](https://developers.openai.com/siwc/token-sharing-open-source/preview-limitations)
- [Accounts and sessions](https://developers.openai.com/siwc/token-sharing-open-source/profiles-and-sessions)
- [Errors and recovery](https://developers.openai.com/siwc/token-sharing-open-source/errors-and-recovery)
- [UI/UX guidelines](https://developers.openai.com/siwc/ui-ux-guidelines)
