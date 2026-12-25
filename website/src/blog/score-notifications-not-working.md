---
heading: "Live score notifications not working, or late? How to fix it"
title: "Live Score Notifications Not Working or Late? Fixes"
description: "Score alerts missing or minutes late on your iPhone? Check these settings in order, see where the delay comes from, and learn what you can't change."
blurb: "The settings to check, in order, and why some delay is normal."
date: "2026-12-24"
art: hockey
next: [score-on-iphone-lock-screen, sports-app-without-spoilers, live-scores-apple-watch]
faqItems:
  - q: "Do score notifications work without internet?"
    a: "No. The phone needs Wi-Fi or mobile data to receive them. When you're back online you may get an old one, or only the latest."
  - q: "Why do I get a goal alert twice?"
    a: "Usually because two apps are telling you, or the same app is on your iPhone and your Mac. Turn it off in one of them."
  - q: "Why did the score in an alert change back?"
    a: "The goal or the touchdown was probably overturned after a review. The app had already told you about the first decision."
---
**If score notifications don't arrive, a setting is usually holding them back: the app's own alerts, its permission in Settings, a Focus or the Scheduled Summary. If they arrive late, some delay is normal, because the news has to pass through several hands before it reaches your phone.**

## Why am I not getting score notifications?

Go through these in order. The menus are the ones in iOS 27, from [Apple's guide](https://support.apple.com/guide/iphone/iph7c3d96bab/ios).

1. **Check the app's own alert settings.** Following a team and getting alerts for it are often two different switches. See which events are on, too. You may have asked for final scores only.
2. **Check that it's allowed to notify you.** Open Settings, tap Notifications, then the app. **Allow Notifications** has to be on, and at least Lock Screen and Banners under Alerts.
3. **Check the Scheduled Summary.** If you use it, the app may be saving its alerts for the evening. On the same page, under Notification Delivery, choose **Immediate Delivery**.
4. **Check your Focus.** Do Not Disturb, Sleep and Work can all silence a scores app. Open Settings, tap Focus, choose the one you use, tap Apps and allow it.
5. **Check your other devices.** With **Share Across Devices** on, a Focus from your Mac or iPad also silences the phone.
6. **Update the app, then restart the phone.** It's dull advice, and it costs you two minutes.

Is it only the sound that's missing? Then look at **Sounds** on the app's page in Settings, and check that the phone isn't on silent.

## Are the alerts going to your Apple Watch?

This one catches a lot of people out. Notifications go to your watch or your iPhone, [but not to both](https://support.apple.com/en-us/108369). If the phone is locked and the watch is on your wrist and unlocked, the watch gets them.

So a quiet phone may be working as it should. If you'd rather have the alerts on the phone, open the Watch app, tap Notifications, and turn the scores app off under **Mirror iPhone Alerts From**.

## Why are my score notifications late?

An alert makes a longer trip than you'd think:

1. Something happens on the pitch.
2. Somebody or something records it.
3. The app's service picks it up and decides who wants to know.
4. Apple's notification service passes it on.
5. Your phone shows it, if it's online and nothing is in the way.

Each step takes a little time. Apple calls its own part [a "best-effort service"](https://developer.apple.com/documentation/usernotifications/sending-notification-requests-to-apns). If it can't deliver an alert at once it may store it for later, and it keeps only one for each app. After an hour without a signal you may see the last goal and none of the ones before it.

In our app, alerts usually arrive within a minute or so, depending on the sport. No scores app can promise you every alert on the second, and that includes ours.

**What you can do about it:** use a good connection, choose Immediate Delivery, and turn off alerts you don't need. **What you can't do:** make the app hear about a goal sooner.

## Why does the alert come before the TV shows it?

Because your stream is even later than the alert. That's a different problem, and for that one you want fewer notifications. We wrote about [keeping the score away from yourself](/blog/sports-app-without-spoilers/).

## The score on my Lock Screen has stopped moving

That's a Live Activity, which has settings of its own.

- **Check that it's allowed.** Settings, Apps, the scores app, Live Activities.
- **Look for a "More Frequent Updates" switch there.** Apple Sports [has one](https://support.apple.com/guide/apple-sports-app/adjust-settings-apda22e1e9a9/web). It uses more battery.
- **It may be too old.** iOS ends a Live Activity after eight hours, though it can stay on the Lock Screen for a while after that. Start it again.

## If it's our app

On an iPhone, open **Settings** inside the app:

- **Match alerts** has to be on.
- **Alert me about** decides how much you hear. Big moments has goals, tries, touchdowns, wickets, sets and final results. For kick-off and red cards, choose Key moments.
- **Background updates** should say On. If it says Off, tap **Reconnect**.

On a Mac, the app has to be running. Turn on **Open at login** so that a restart doesn't end your alerts.

Some sports are quiet on purpose. Nobody wants a buzz for every basket, so for the [NBA](/nba/) the usual setting tells you about the start, half-time, a close finish and the result. In the [Premier League](/premier-league/) you get every goal, and in [cricket](/sports/cricket/) every wicket.

And if scores stop reaching us, the app says that they're delayed. It won't show you an old score as if it were the current one.

## Still nothing?

Try a different match before you blame the phone. Small competitions are often covered later, or in less detail. If big matches are silent as well, write to the people who make the app and tell them the match, the time and your iOS version. For ours, that's [the support page](/support/).
