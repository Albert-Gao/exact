# Recipe: measure an app with Expo Observe

An Exact app sends [Expo Observe](https://docs.expo.dev/eas/observe/introduction/)
the startup and navigation metrics that an Expo app sends, and its own events,
errors and user feedback. This works on iOS, macOS, Android, Linux and the
web. Observe is built into Exact, so `bun exact.mjs add` does not install it.

1. **Turn Observe on** in `app.json`. `projectId` is the app's EAS project ID:

   ```json
   {
     "launch": ["observe"],
     "moduleConfig": { "observe": { "projectId": "your-EAS-project-UUID" } }
   }
   ```

   A development build sends nothing unless `moduleConfig.observe` also has
   `"dispatchInDebug": true`.

2. **Mark what is still loading.** Time to interactive ends at the first frame
   where nothing on screen is loading. It waits for placeholders, streams,
   short `after` tasks and images. To make it wait for anything else, mark the
   element busy: `column aria-busy=(not ready)`.

3. **Send your own events** from actions. The attributes are a shape that you
   construct in the call:

   ```contract
   shape Checkout
     items: number

   shape Plan
     tier: string

   component App
     state items = 2
     action upgrade
       observeAttributes(Plan(tier="pro"))
     action checkout
       observe("checkout.completed", Checkout(items=items), "info")
     action rate(stars: number)
       observeFeedback("checkout", "", stars, 1, 5)
     view
       column padding=16 gap=8
         button press=upgrade testId="upgrade"
           text "Upgrade"
         button press=checkout testId="checkout"
           text "Check out"
         button press=rate(5) testId="rate"
           text "Rate 5 stars"
   ```

   `observeError(message, type)` reports an error. An event name must not
   start with `expo.`. Feedback text can hold personal data: declare it in the
   iOS privacy manifest, the App Store privacy label and the Google Play Data
   safety form.

4. **Check the data.** With `dispatchInDebug`, use the app and find the data
   in the [Observe dashboard](https://docs.expo.dev/eas/observe/dashboard/).
   On Apple platforms, `EXACT_OBSERVE_LOG=1` prints the startup metrics to
   stderr ([startup marks](../contract-for-agents.md#startup-marks-of-any-build-exact_observe_log1)).

The settings, the metrics and the rules for events and feedback are in the
guide's [Expo Observe section](../contract-for-agents.md#expo-observe).
