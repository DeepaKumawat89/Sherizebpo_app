# Draft: Meta attribution disclosure

This is a review proposal only. It has not been applied to the in-app policy.
Confirm the exact Meta data categories, retention, and consent requirements for
the configured app and regions before approval or publication.

The current Android integration is limited in app code to Meta SDK automatic
app-install and app-launch measurement. The repository contains no explicit
Meta purchase, subscription, location, KYC, payment, lead, or other custom-event
calls, and the resolved Android dependency graph contains no Google Play
Billing Client dependency. SDK provider auto-initialization, app-event logging, and advertiser-ID
collection start disabled in the Android manifest; the SDK initialization
provider is removed from the merged manifest. The app manually initializes the
SDK only after an explicit allow choice. On withdrawal, automatic event
logging and advertiser-ID collection are disabled, automatic event flushing is
changed to explicit-only, and the stored choice is false, so cold startup does
not initialize Meta. The SDK has no public queue-clear API; already in-flight
and persisted events still require device verification. Production activation is
additionally disabled by default (`ENABLE_META_ATTRIBUTION` must be explicitly
enabled in a reviewed build). The precise identifiers, technical fields,
downstream SDK fields, retention, queue behavior after withdrawal, and Meta
dashboard settings have not yet been independently verified; avoid
presenting the proposed language as a confirmed data inventory.

## Minimum edits

### 1. Device & Usage Data

Add a sentence to the existing description:

> If you choose to allow advertising attribution, and this feature is enabled
> for the app release, Sherize uses the Meta SDK for automatic app-install and
> app-launch measurement. The SDK may transmit app-event and device information
> and, when enabled and available, the Android Advertising ID. You can change
> or withdraw this optional choice at Settings > Advertising Attribution.

### 2. Information Sharing

Add a provider entry:

> **Advertising attribution (Meta):** When you allow this optional measurement
> and it is enabled for the app release, the Meta SDK may send automatic
> app-install and app-launch events and associated device information to Meta
> Platforms, Inc. The exact fields and retention must be confirmed against the
> configured SDK and Meta settings before approval. This integration does not
> register purchase, subscription, location, KYC, payment, lead, or other
> Sherize custom events.

### 3. App Storage & Operations

Replace the sentence that says technical/activity data is not used for
third-party advertising with:

> Operational data is used to provide app features, investigate errors, and
> protect accounts. Separately, if you allow optional Meta attribution,
> limited app-event and device information is shared with Meta to measure app
> installs and launches. You can change or withdraw this choice at Settings >
> Advertising Attribution.

Remove the absolute statement `We do not use this data for third-party
advertising` only after the consent path and disclosures are approved and
implemented. Keep the existing location-use statement; the Meta integration is
not intended to collect Sherize attendance location.

## Before approval

- Confirm automatic App Events and all device fields Meta actually receives
  for this app, including Advertising ID and Android Privacy Sandbox behavior.
- Confirm Android SDK behavior on consent withdrawal, pending event queues, and
  process restart using the exact shipped SDK artifact. The bridge switches to
  `EXPLICIT_ONLY` flush mode, but it does not clear Meta's private event queue.
- Audit Meta dashboard settings for automatic logging and any server-side
  events that are not visible in this Flutter repository.
- Obtain policy, regional, Play Data safety, and Advertising ID declaration
  approval before enabling `ENABLE_META_ATTRIBUTION` in a production build.
- Align the Play Data safety form and Advertising ID declaration with the
  shipped manifest and actual behavior.
- Confirm Meta app dashboard settings do not enable automatic logging or
  purchase events outside the app's consent gate.
