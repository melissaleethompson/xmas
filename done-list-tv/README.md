# done tv

an Apple TV app for the kids: finish your must-dos and 3 two-minute chores, a grown-up checks them, and the TV is theirs again. each check-in earns a new pet (festive in December).

## build it on the Mac (about 20 minutes)

1. install Xcode from the Mac App Store and open it once so it finishes setting up.
2. File → New → Project → tvOS → App. name it `DoneTV`, interface SwiftUI, language Swift.
3. delete the `ContentView.swift` and `DoneTVApp.swift` Xcode made.
4. drag `DoneTV/DoneTVApp.swift`, `DoneTV/Store.swift` and `DoneTV/Views.swift` from this folder into the project (tick "copy items if needed").
5. drag the `DoneTV/Pets` folder in too: choose "create groups" and make sure the DoneTV target is ticked, so the pictures ship with the app.
6. Xcode → Settings → Accounts: sign in with your Apple ID. in the project's Signing & Capabilities, pick your team.
7. on the Apple TV: Settings → Remotes and Devices → Remote App and Devices. in Xcode: Window → Devices and Simulators, and pair the TV when it shows up (the Mac and TV must be on the same Wi-Fi).
8. pick the Apple TV as the run target and press ▶. the app installs and opens.

with a free Apple ID the app stops opening after 7 days, and you just press ▶ again from the Mac. the paid Apple Developer Program ($99/year) makes it last a year and allows TestFlight.

## first setup on the TV

- open the app → **Grown-ups** → PIN `1234`.
- rename the kids, add each kid's daily must-dos (homework, feed the cat…), set who checks, and **change the PIN**.
- add the chores your family really does under "our family's chores". they slowly replace the starter list, along with each kid's most-checked chores.

## how a day works (built for the Siri Remote)

1. kid picks their card on "who's here?".
2. swipe around the big cards, click to tick. click again to untick.
3. once the must-dos and 3 chores are ticked, a party plays and says to text the checker.
4. the checker comes over and enters the PIN, then marks each item **done right** or **not quite**. "not quite" sends it back pink with "try again", and the kid can't unlock until it's redone and checked.
5. when everything is checked: "TV time unlocked" and a new pet.

the back/menu button always closes a screen. motion is calmer if the TV has Reduce Motion on.

## the honest part: the app can't lock the TV

Apple doesn't let tvOS apps block other apps. Screen Time's app-blocking tools (Family Controls) only exist on iPhone, iPad and Vision Pro, so no app, including this one, can hold the TV hostage. pick one of these to actually enforce it:

- **hold the remote** (simplest): the kid gets the remote to open done tv, and gets it back to keep after the check.
- **restrictions passcode**: Settings → General → Restrictions on the Apple TV. lock app installs, ratings and purchases so things stay tidy (it limits content, it doesn't lock the TV).
- **router pause**: most mesh/router apps (eero, Google, Nest, Orbi…) can pause the Apple TV's internet. pause it in the morning and unpause it after the check.

## later ideas

- sync with iCloud (CloudKit) so the web done list and the TV share one record.
- approve from your phone instead of walking over.
- per-kid Apple TV profiles.

## privacy

everything is stored on the Apple TV only (UserDefaults), and days older than two weeks are deleted. nothing is sent anywhere.
