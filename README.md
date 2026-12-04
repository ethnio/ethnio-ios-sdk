# Ethnio SDK for iOS

The Ethnio SDK shows Ethnio app intercepts in your app. You can show a study's intercept at a moment that you pick, if Ethnio says yes. You can also record app events, such as a finished checkout, and let triggers show the intercept.

To report an issue with the iOS SDK, contact Ethnio support.

## Requirements

The SDK needs iOS 15 or later, Swift, and Swift Package Manager. It has no Objective-C interface, and we don't publish a CocoaPods package.

Ethnio built and checked the framework with Xcode 27.2 (build 27B52).

## Installation

1. In Xcode, select File, then Add Package Dependencies.
2. Paste `https://github.com/ethnio/ethnio-ios-sdk` into the search field.
3. Select "Up to Next Major Version" from 1.1.0.

In a `Package.swift` manifest, add the package and the `EthnioSDK` product to your target:

```swift
dependencies: [
  .package(url: "https://github.com/ethnio/ethnio-ios-sdk", from: "1.1.0"),
],
targets: [
  .target(
    name: "MyApp",
    dependencies: [
      .product(name: "EthnioSDK", package: "ethnio-ios-sdk"),
    ]
  ),
]
```

### Camera and microphone questions

Add `NSCameraUsageDescription` to your Info.plist if your study records video, has a tech check, or has an image upload question, which can open the camera for a photo. For video and the tech check, also add `NSMicrophoneUsageDescription`.

The camera and the microphone work only on a page with a secure context. The WebView gives a secure context to an https page but never to an http page from a development server on the local network. On such a page, the browser has no `navigator.mediaDevices`, and the tech check shows "Could not start devices". A test server needs an https address, for example through a tunnel such as ngrok.

### App-Bound Domains

The SDK doesn't work in an app that uses App-Bound Domains (the key `WKAppBoundDomains` in its Info.plist). WebKit then blocks the messages from the page to the SDK, even when the list includes the Ethnio host. The intercept doesn't show, and the `failed` event has the reason `timeout`.

## Quick start

1. Set your organization's SDK key once, before your first SDK call: `Ethnio.sdkKey = "<key>"`.
2. Register a study, and show its intercept if Ethnio says yes.

```swift
import EthnioSDK

// At launch, or when you know who the user is.
Task { @MainActor in
  // Set your organization's SDK key once, before the first call.
  Ethnio.sdkKey = "<key>"
  if await Ethnio.registerIntercept(studyId: 12345, embeddedData: ["plan": "pro"]) {
    Ethnio.display(studyId: 12345)
  }
}

// Later, on any screen.
if Ethnio.isActive(studyId: 12345) { Ethnio.display(studyId: 12345) }

Ethnio.onEvent = { event in print(event) }
```

Replace `<key>` with your SDK key and 12345 with your study's id. You'll find both on the Publish page of each study, in the code under App Intercept.

Call the SDK on the main thread, except `recordEvent`, which works from any thread.

## Show a study

Your app decides when the intercept can show, and Ethnio decides whether it shows. The study must be turned on and its targeting rules, sampling, cookie, and robot check must also pass.

`registerIntercept` sends a status request, which asks Ethnio whether the intercept can show now. `registerIntercept` returns the answer and keeps it for `isActive`, which returns the last answer and sends no request.

The SDK sends a new status request when your app calls `registerIntercept` again, or when the app returns to the foreground and the last answer is older than 15 minutes.

`display` loads the page and shows the intercept once the page is ready, and `Ethnio.hide()` closes the intercept.

If the study is turned off after a yes, the page responds with 403, and the SDK then sends `failed(reason: .turnedOff)`. Until the next status request, `isActive` returns false and `statusReason` returns `turned_off`.

### Without Swift concurrency

If your app doesn't use Swift concurrency, pass a `completion` closure to `registerIntercept` instead, and the closure runs on the main thread.

### Embedded data

`embeddedData` goes to the study's targeting rules and embedded data questions. A value can contain any character, including `+` and `;`, but a targeting rule can't read a key with brackets, such as `user[plan]`.

Some keys have a fixed meaning:

- `email`, `name`, and `phone`: These keys fill the study's contact questions, and if a contact question has "Hide question if prepopulated" turned on, the participant doesn't see it.
- `preview`, `sdk_key`, `l`, and `invite_done`: The SDK doesn't send these keys, so use the `preview` and `language` parameters of `registerIntercept` instead and set the SDK key in `Ethnio.sdkKey`. The page adds `invite_done` itself when the participant changes the language on a question page, so the page loads again without the invite.
- Keys that start with `ethnio_`: The SDK uses this prefix for its own parameters, so it doesn't send these keys.

### Language and preview

`language` sets the language of the study's texts, with a BCP 47 code such as `fr` or `pt-BR`.

Set `preview: true` to show a study that's turned off, but use it only for testing. A preview intercept sends the same events as a real one (`displayed`, `submitted`, and `closed`), so don't reward or count submissions while you test.

A preview intercept has no delay, unless the study's setting "Show delay in preview" is turned on.

### Status reasons

If Ethnio answers no, `Ethnio.statusReason(studyId:)` returns the reason. If your app calls `display` anyway, the `failed` event gives the same reason as a case, shown in parentheses:

- `turned_off` (`turnedOff`): The study is turned off.
- `not_targeted` (`notTargeted`): The targeting rules don't match.
- `outside_of_sample` (`outsideOfSample`): The sampling ("Display interval") didn't pick this phone.
- `already_displayed` (`alreadyDisplayed`): The study's Cookie setting is on, and someone on this phone closed or submitted the intercept in the last 30 days.
- `robot` (`robot`): The request looked like it came from a robot.
- `legacy_editor` (`legacyEditor`): The study doesn't use the New Editor.
- `not_found` (`notFound`): No study has this id.
- `wrong_key` (`wrongKey`): The SDK key belongs to another organization.
- `no_sdk_key` (`noSdkKey`): Your app didn't set an SDK key.
- `network` (`network`): The status request failed.

## Triggers

A trigger names an app event, its conditions, and the study to show. Your team adds a study's triggers on its Publish page, on the "Triggers" tab of the app intercept. Your team can change the conditions and the study of a trigger without an app release. Your app receives triggers from a registered study or from an activation code.

A trigger can use only an app event that your app records. A new event name needs a new `recordEvent` call in your app, which means an app release. Give your team the exact event names.

An intercept that a trigger of the activation code shows is a trigger intercept. An intercept from `display(studyId:)` or after a match of a registered study is a direct intercept.

### Triggers of a registered study

A registered study is a study that your app registered with `registerIntercept`. When Ethnio answers the status request with yes, the SDK receives the study's triggers, and `recordEvent` then checks each app event against them. If a trigger matches, the SDK shows the study's intercept without an activation code.

```swift
import EthnioSDK

// At launch, after you set the SDK key.
Task { @MainActor in
  Ethnio.sdkKey = "<key>"
  await Ethnio.registerIntercept(studyId: 12345, embeddedData: ["plan": "pro"])
}

// Later, from any thread, when the app event occurs.
Ethnio.recordEvent("checkout_done", properties: ["cart": "full"])
```

If you want the triggers to decide when the intercept shows, don't call `display(studyId:)` for this study.

How a match works:

- The SDK uses a study's triggers only while the study's last answer is yes, and a failed status request brings no triggers.
- The SDK keeps these triggers in memory only, so call `registerIntercept` again each time the app starts.
- A trigger matches by the rules in "App events" for the event name, the conditions, and the event properties.
- The status request already applied the study's targeting rules, sampling, Cookie setting, and robot check, so the SDK doesn't apply the sampling and the cookie again after a match. The targeting rules read only the `embeddedData` of `registerIntercept`, not the event properties.
- A match of a registered study always wins over the activation code's triggers, and if triggers of two registered studies match, the oldest trigger wins.
- A no answer stops only the triggers that came with the registration, so any triggers that your activation code has for the same study still apply with their own rules.
- In the cases of "When the SDK drops an app event", the SDK also drops a match of a registered study. The Minimum time between intercepts and outdated triggers of the activation code are the exceptions.

After a match:

- The SDK loads the study's page and sends no status request.
- A 403 works as it does for `display` (see "Show a study"), and any other page response of 400 or more gives `failed(reason: .network)`.
- The page never responds to this intercept with 409.
- The intercept writes the study's cookie, like an intercept from `display(studyId:)`. If the Cookie setting is on and the participant closes or submits the intercept, `isActive` returns false, `statusReason` returns `already_displayed`, and the study's triggers stop. The next status request sends the cookie, so the answer then stays no for 30 days.

Previews and new answers:

- With `preview: true`, the triggers also match while the study is turned off. The intercept is then a preview intercept, which writes no cookie and doesn't stop the triggers.
- Use `preview: true` in a test build to test event names and conditions.
- Each new answer replaces the study's triggers, and after a `registerIntercept` call with different embedded data, language, or preview value, the study has no triggers until the new answer arrives.

With `Ethnio.logLevel` set to `debug`, the Xcode console shows `status 12345: true, 1 trigger` for a yes. A match then logs `app event checkout_done: trigger 12 matches, loads registered study 12345`.

### Register an activation code

Your app registers an app intercept activation code, and then records its app events. The code's triggers say which app event shows which study.

```swift
import EthnioSDK

// At launch, after you set the SDK key.
Task { @MainActor in
  Ethnio.sdkKey = "<key>"
  await Ethnio.registerAppActivationCode("k3x9q-app", embeddedData: ["plan": "pro"])
}

// Later, from any thread, when the app event occurs.
Ethnio.recordEvent("checkout_done", properties: ["cart": "full"])
```

Replace `k3x9q-app` with your activation code, which the "Manage App Intercept Activation Codes" window shows in "Activation code (not editable)". The "Triggers" tab shows the `registerAppActivationCode` line for the study's code and a `recordEvent` line for each trigger.

If your app doesn't use Swift concurrency, pass a `completion` closure to `registerAppActivationCode`, and the closure runs on the main thread.

When your app registers an activation code, it receives the triggers of the code's studies that are turned on and use the app intercept. It receives at most 25 triggers from at most 10 studies, and if the code's studies have more triggers, the oldest triggers win.

#### Trigger fetch

`registerAppActivationCode` sends a trigger fetch, which asks Ethnio for the code's triggers. The call returns true when the SDK has the code's triggers, from this fetch or from the copy of the last answer on the phone. A code without triggers also returns true. The call returns false for an unknown activation code, for an SDK key of another organization, or without an SDK key. It also returns false when the fetch fails and the phone has no copy.

- The SDK keeps one activation code registration, so a call with another activation code or another `Ethnio.sdkKey` replaces the earlier one at once. From then on, no trigger of the earlier code shows an intercept.
- Each trigger fetch counts as one page view on your plan. After each app start, the first registration sends a trigger fetch. The SDK fetches again when the app returns to the foreground and the last answer is older than 15 minutes.
- Another registration of the same code takes the new `embeddedData` and `language`. While the last answer is less than 15 minutes old, this registration sends no fetch and returns true, so your app can register the activation code on every screen. After a match shows an intercept, this rule changes (see "Triggers stop after a match").
- The SDK keeps the last answer in the file `EthnioSDK/display_triggers.json`, in Application Support, and the file holds a digest of the SDK key, not the key itself. After an app start, the triggers work before the fetch answers, even without a network. The SDK uses the file only for the same server, activation code, and SDK key.
- For an unknown activation code or an SDK key of another organization, the SDK also removes the triggers that it keeps, and the Xcode console shows an error.

#### Pick the activation code of a study

On the study's "Triggers" tab, "Register the activation code" has the "App intercept activation code" select, where your team picks the code, and the "Manage activation codes" button. In the "Manage App Intercept Activation Codes" window, your team can add, change, and remove codes, but only the account owner and admins can do that. If a study uses both the web intercept and the app intercept, your team picks the code on the "Triggers" tab of the app intercept.

A study can use only one activation code, so to show a study in more than one app, use the same activation code in each app. For a test build, use a test code with a copy of the study that's turned on. A copy keeps the study's triggers but not its activation code, so pick the test code on the "Triggers" tab of the copy's app intercept.

### App events

`recordEvent` gives one app event to the SDK, which checks it against the triggers of registered studies and of the activation code, on the phone and on the main thread. `recordEvent` returns at once with no return value, and the SDK keeps no app events.

- The SDK trims spaces and tabs from both ends of the event name, and the name must then match the trigger's event name exactly, including letter case. A trigger's event name has at most 100 characters.
- Ethnio reserves names that start with `ethnio:`, so the SDK drops these app events, except the preview event.
- A trigger matches when the event name is the same and every condition passes. A condition passes when the embedded data of the match have its key with one of its values, and a missing key fails.
- The embedded data of the match are the `embeddedData` of the activation code registration or of `registerIntercept`, with the event properties on top. If both have the same key, the event property wins. The embedded data of the match also go to the study's embedded data questions.
- The `embeddedData` and `language` of the activation code registration apply to each intercept that a trigger of the code shows, as in `registerIntercept`. So `email`, `name`, and `phone` also fill the contact questions.
- If no registered study matches and more than one trigger of the activation code matches, the oldest trigger wins. One app event shows at most one intercept.
- The SDK keeps at most 20 event properties:
  - A key can have the letters a to z and A to Z, the digits, `_`, and `-`, with at most 100 characters.
  - A value can have at most 255 characters.
  - The SDK drops event properties that break these rules and the keys that it never sends as embedded data (see "Embedded data").
  - If more than 20 event properties remain, the SDK keeps the first 20, in the order of the character codes of their keys.
  - The event properties of one app event can use up to 2,000 bytes together, and past that, the SDK drops those whose keys come last in that order.
  - In a key or a value, the letters a to z and A to Z, the digits 0 to 9, `-`, `.`, `_`, and `~` count as 1 byte each.
  - Every other character counts as 3 bytes for each byte it takes in UTF-8. For example, a Cyrillic letter counts as 6 bytes.
  - Each event property also counts 2 bytes for `=` and `&`.

With `Ethnio.logLevel` set to `debug`, the Xcode console shows what the SDK did with each app event, for example `app event checkout_done: no trigger matches`.

### When the SDK drops an app event

App events never wait. The preview event follows its own rules in "Preview event", but the SDK drops any other app event in these cases and `onEvent` receives nothing:

- Your app didn't set an SDK key. An app can record many app events, so the Xcode console reports this case only with `Ethnio.logLevel` set to `debug`.
- The SDK has no triggers yet, which is the case when the activation code registration has no answer and no registered study has triggers. For example, your app didn't register the activation code or a study, the first answer didn't arrive yet, or your app changed `Ethnio.sdkKey` after it registered the activation code. It's also the case after a match showed an intercept (see "Triggers stop after a match").
- The SDK holds outdated triggers after the page of a trigger intercept responds with 403 or 409. Until the next trigger fetch answers, the SDK drops each app event that no registered study matches. While the trigger fetch fails, an app event starts a new trigger fetch at most once a minute.
- An intercept is on screen or loading, or a device preview by QR code waits for its status answer. The SDK never closes an intercept for an app event.
- An earlier app event matched a trigger, and the SDK is reading the phone's cookies for it.
- The app isn't in the foreground.
- The code's Minimum time between intercepts isn't over yet.

### Trigger intercepts

After a match, the SDK loads the study's page as for a registered study (see "Triggers of a registered study"), except that a 403 or 409 page response works differently. An app event that matches nothing, or a study that the SDK skips, gives no `failed` event.

- A trigger applies only while its study is turned on and published as an app intercept, except for a registration with `preview: true` (see "Triggers of a registered study").
- Instead of the study's targeting rules, a trigger intercept uses the event name and the conditions as its targeting.
- The SDK skips a study whose sampling leaves out this phone, which uses the same sample seed as for the status request.
- If the Cookie setting of a study is on, the SDK skips the study while its cookie is on this phone.
- A trigger intercept sends no status request, and its page load counts as one traffic and one display for the study.
- The page of a trigger intercept can respond with 403, for example when the study is turned off. It can also respond with 409 when the code's triggers changed after the answer on this phone. If either response comes before the intercept shows, `onEvent` receives nothing. The SDK then fetches the triggers again at once. After a 403, the SDK also skips the study until the code's triggers change or the app returns to the foreground more than 15 minutes after the last answer. After a 403, if your app registered the study with `registerIntercept`, `isActive` returns false for it, and `statusReason` returns `turned_off`.
- After `displayed`, the intercept can load the page again, for example after a language change. If the page then responds with 403, `onEvent` receives `failed(reason: .turnedOff)`, as for a direct intercept.
- A trigger intercept writes the study's cookie and changes the last answer of `registerIntercept` for the study, as a direct intercept does (see "Triggers of a registered study").
- `Ethnio.hide()` closes a trigger intercept. It also stops a match while the SDK reads the cookies, before the intercept starts to load, and `onEvent` then receives nothing. `hide()` doesn't stop an app event that your app recorded in the same turn of the main thread. The SDK checks that app event after `hide()` returns.
- Only one intercept is on screen at a time, so to tell a trigger intercept from a direct one, compare the event's `studyId` with your own `display` calls.

### Minimum time between intercepts

- The `displayed` event of a trigger intercept starts the Minimum time between intercepts of its code. Until this time is over, the SDK shows no trigger intercept of that code, including an intercept of the same study.
- Your team sets this time for each code with "Minimum time between intercepts" in "Manage App Intercept Activation Codes". The options are 1, 2, 3, and 12 hours, and 1, 2, 3, and 30 days, with 1 hour as the default.
- The Minimum time between intercepts stops only trigger intercepts, not direct intercepts, and neither a direct intercept nor a preview intercept starts it.
- The phone keeps the start time in `UserDefaults`, so the Minimum time between intercepts continues after the app or the phone restarts.

### Triggers stop after a match

When a match shows an intercept, the SDK removes every trigger on this phone, including the triggers of registered studies and of the activation code. That way, the app user doesn't see another study's intercept at the next app event.

- This happens at the intercept's `displayed` event.
- A new `registerIntercept` call brings back the triggers of its study.
- A new activation code registration brings back the code's triggers. This call reads the last answer on this phone and then sends a trigger fetch, even if that answer is less than 15 minutes old.
- Returning to the foreground after 15 minutes doesn't bring the triggers back, and neither does a `registerIntercept` call that started before the intercept showed.
- A preview intercept doesn't remove triggers, whether it comes from a registration with `preview: true`, from the preview event, or from a QR code in "Preview in your app".
- An intercept from `display(studyId:)` doesn't remove triggers, and neither does an intercept that fails before `displayed`.
- The answers that the SDK keeps don't change, so `isActive`, `statusReason`, and `display(studyId:)` work as before. The code's Minimum time between intercepts doesn't change either.

With `Ethnio.logLevel` set to `debug`, the Xcode console shows `triggers removed after the card of study 12345` when the SDK removes the triggers. For each later app event, it shows a line such as `app event checkout_done: no triggers yet`.

### Preview event

`Ethnio.recordEvent("ethnio:preview:12345")` shows study 12345 as a preview. Use it to test the link between the code and the study, for example from a debug menu of a test build.

- The preview event needs an activation code registration, and without one, the SDK drops the preview event and only the Xcode console says why. After a match shows an intercept, register the activation code again first.
- The registered activation code must have a trigger for the study, or the page responds with 404 and `onEvent` receives `failed(reason: .network)`.
- The preview event also shows a study that's turned off. It skips the match, the sampling, the cookie, and the Minimum time between intercepts, and its intercept writes no cookie.
- The SDK drops the preview event while an intercept is on screen or loading. It also drops it while a device preview by QR code waits for its status answer, or while the app isn't in the foreground.
- The preview event doesn't test the event name and the conditions (see "Triggers of a registered study"). To test them with an activation code, use a test code with a copy of the study (see "Pick the activation code of a study").

## Events

`Ethnio.onEvent` receives each intercept event on the main thread, for direct intercepts and trigger intercepts. Each event has only the `studyId`, so your app can receive the events of an intercept that it didn't show with `display(studyId:)`. An example is the intercept after a match of a registered study. These events aren't the app events that your app records with `recordEvent`.

After a match, `onEvent` receives the intercept events from the moment the page starts to load. Before that, only the Xcode console says what happened with the app event.

- `displayed`: The intercept starts to appear on screen. The SDK sends this event even if the participant closes the intercept before it's fully on screen.
- `submitted(qualified:)`: Ethnio saved the participant's answers, and `qualified` is "qualified", "disqualified", or "neutral". If the study was turned off while the intercept was open, the intercept shows its ending without this event.
- `closed(reason:)`: The intercept closed, and the `reason` is `participant`, `app`, `ending`, or `system`.
  - `system`: The system ended the intercept, and the SDK sends this reason when:
    - The app went to the background before the intercept showed.
    - The web content process of the page ended while the intercept was on screen.
    - The window scene disconnected while the intercept was on screen.
- `failed(reason:)`: The intercept didn't show, and the `reason` is one of the reasons in "Status reasons", or one of these cases:
  - `notActive`: The study doesn't show right now, and Ethnio gave no reason. For example, the first answer hasn't arrived yet. After `clearCookie`, the SDK also sends this case until the next answer.
  - `notRegistered`: Your app called `display` for a study id that `registerIntercept` never saw.
  - `busy`: Another intercept is on screen or still loading, for example a trigger intercept.
  - `noWindow`: Your app has no window scene, so the SDK has nowhere to show the intercept.
  - `network`: The status request failed or the page didn't load, and the case holds the system error. The SDK also sends this case when:
    - The web content process of the page ended before the intercept showed.
    - The window scene disconnected before the intercept showed.
  - `timeout`: The page didn't send `loaded` within 30 seconds.

## Preview in your app

You can see a study inside your app before participants do. On the study's Publish page, find the "Preview in your app" section and enter your app's URL scheme in "App link scheme". Each study keeps its own scheme. The section then shows a QR code with the link `<scheme>://ethnio/preview/<study id>`, and when you scan it with your phone, your app opens the study in preview.

The link holds the study id, and your app's SDK key proves your organization, so your app previews only your organization's studies. Set `Ethnio.sdkKey` before your app passes the link to the SDK, or the SDK ignores the link and writes an error to the Xcode console. If the key belongs to another organization, the `failed` event has the reason `wrongKey`.

Your app needs two changes:

1. Add your URL scheme to the app target. In Xcode, select the target, then Info, then URL Types.
2. Pass every link that your app opens to the SDK. In SwiftUI, add this modifier to the root view:

```swift
.onOpenURL { url in _ = Ethnio.handleLink(url) }
```

With UIKit, call `Ethnio.handleLink(url)` in `application(_:open:options:)`. A UIKit app with scenes receives links in two places. If the link starts the app, it's in `connectionOptions.urlContexts` of `scene(_:willConnectTo:options:)`, and if the app is already running, the link arrives in `scene(_:openURLContexts:)`. Pass the URL of each context to `Ethnio.handleLink(_:)`:

```swift
// In scene(_:willConnectTo:options:)
connectionOptions.urlContexts.forEach { _ = Ethnio.handleLink($0.url) }
// In scene(_:openURLContexts:)
URLContexts.forEach { _ = Ethnio.handleLink($0.url) }
```

`handleLink` returns true for an Ethnio link and false for your app's own links.

The preview also shows a study that's turned off, and it ignores the targeting rules, the sampling, the cookie, and the robot check.

Use the preview event `ethnio:preview:<study id>` if you want to check that the study is properly connected to the app intercept activation code (see "Preview event").

## What the SDK sends

The SDK adds these parameters to the status request and to the page:

- `ethnio_platform`: Always `ios`.
- `ethnio_os_version`: The iOS version, such as `17.5`.
- `ethnio_device`: The phone's model identifier, such as `iPhone16,1`.
- `ethnio_app_version`: Your app's version.
- `ethnio_app_build`: Your app's build number.
- `ethnio_sdk_version`: The SDK version.
- `ethnio_app_sessions`: The number of app sessions on this phone. After the app starts, the first `registerIntercept` call, activation code registration, or preview link adds one, and after that, every return to the foreground adds one. An app start without such a call doesn't count.

Targeting rules can use these seven names and compare exact values. The response keeps the seven values, unless the Ethnio account has "Disable Metadata" turned on.

The SDK also adds `ethnio_sample_seed`, the phone's sample seed for the sampling, to the status request. Only the page receives `ethnio_text_size`, so targeting rules can't use it. It holds the participant's text size in percent, and the SDK adds it only if it's over 100.

The trigger fetch is `GET /sai/display_triggers/<activation code>`, with no parameters, and it sends no embedded data, no app events, and no cookies. The triggers are the same for everyone. The fetch sends the `ETag` of the last answer in the `If-None-Match` header, and if the triggers didn't change, Ethnio responds with 304.

Every status request, trigger fetch, and page load also sends the SDK key in the `X-Ethnio-Sdk-Key` header.

### Parameters after an app event

The page of a trigger intercept receives the embedded data of the activation code registration, every event property of the app event, and these parameters:

- `ethnio_event`: The event name. The response keeps it as `event`, next to the seven values, even when the account has "Disable Metadata" turned on. To see the name on the responses page, add an embedded data question with a field titled `ethnio_event`.
- `ethnio_trigger`: The trigger's id.
- `ethnio_activation_code`: The app intercept activation code.
- `ethnio_triggers_changed_at`: The time of the last change to the code's triggers, from the answer on this phone.

After a match of a registered study, the page receives the embedded data of `registerIntercept` and every event property of the app event. Of these four parameters, it receives only `ethnio_event` and `ethnio_trigger`. The page of the preview event receives only `ethnio_activation_code`, next to `preview=1`.

The phone applies the sampling itself, so the page of a trigger intercept receives no `ethnio_sample_seed`.

### Show the page in your own WebView

If your app shows the page in its own WebView, without the SDK, it needs two changes:

1. Send the SDK key with the status request and with the page load, in the `X-Ethnio-Sdk-Key` header or the `sdk_key` parameter.
2. Send the WebView's cookies for the Ethnio host with the status request, so the study's Cookie setting also works in your app.

## Privacy

The SDK includes a privacy manifest, and Xcode adds it to your app's privacy report, which you can use for your App Store privacy label. It declares Name, Email Address, Phone Number, Audio Data, Photos or Videos, Product Interaction, Other User Content, and Coarse Location, which comes from the IP address of each submission. Ethnio links each type to the participant, doesn't use it for tracking, and collects it for App Functionality. For accounts with "Disable Metadata" turned on, Ethnio doesn't keep the IP address, city, or country of a submission.

An app event that matches no trigger never leaves the phone. An app event that shows an intercept sends its event name and all its event properties to Ethnio, so don't put personal data in event properties.

## Settings

`Ethnio.sdkKey` is your organization's SDK key. An empty key, or a key with a space or a line break inside it, counts as no key.

Without an SDK key, the SDK sends no requests, and every call except `hide` does nothing:

- `registerIntercept` and `isActive` return false.
- `statusReason` returns `no_sdk_key`.
- `display` sends `failed(reason: .noSdkKey)`.
- Each of these calls writes an error to the Xcode console that says the key is missing.

`Ethnio.logLevel` sets which SDK messages show in the Xcode console, and each message starts with `[Ethnio]`. The levels are `none`, `errors` (the default), and `debug`. With `debug`, you can also inspect the intercept's page in the Safari Web Inspector, on iOS 16.4 or later.

## License

Copyright 2026 Ethnio, Inc. The Ethnio SDK for iOS is available under the Apache License, Version 2.0. See [LICENSE.md](LICENSE.md).
