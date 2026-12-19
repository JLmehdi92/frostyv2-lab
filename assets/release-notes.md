<!-- ONSET release notes: one "## v1.2.0" entry per version, newest first, its date on the next line. -->

## v1.3.6

December 19, 2026

On a VOD, the chat can sit beside the video in landscape, like the live player.

### Improvements

- On a VOD in landscape, double-tap the video to move the chat between over the video, beside it (the video fills its column, not covered), and hidden — the same order and layout as the live player.

## v1.3.5

December 19, 2026

Subscriber-only VODs and live rewind now work reliably.

### Fixes

- Subscriber-only VODs that still showed “you must subscribe” now play, through a direct link when Twitch locks them.
- Live rewind is available again on channels whose VODs are subscriber-only. It no longer gives up permanently after one failed attempt.

## v1.3.3

December 18, 2026

You can rewind a live stream, subscriber-only VODs play for everyone, and watch streaks no longer break when you use the native player.

### New

- **Live rewind:** tap the rewind button on a live stream to jump back up to two minutes. The seek bar shows how far behind live you are, and you can scrub to any moment in the recording. Tap the live chip to go back. Chat replays the messages from the rewound moment, with a banner to switch between the replay and the live chat. The rewound player keeps playing outside the app with its own media notification, and background audio follows the headphones-only setting.
- **Subscriber-only VODs open for everyone:** VODs that were locked behind a subscription now play without one.

### Improvements

- Watch streaks and channel points now count when you watch with the native player. ONSET sends the same minute-watched signal as the official app, so your streaks stay alive and channel points keep adding up.
- The rewind controls have their own settings sheet, skip buttons, a busy indicator while the recording loads, and a seek bubble that shows time behind live.
- The rewind banner fits every side chat width: stacked buttons when narrow, wrapping ones otherwise.
- A failed recording drops silently instead of blocking the stream.
- Streams without low latency keep two segments and stop the drain after a stall.

### Fixes

- A stall right after a reload no longer drops the drain.
- The live stays quiet behind another screen while it comes back from a rewind.
- An implausible IVS frame rate is treated as unknown instead of crashing the stats overlay.
- The recording’s settings sheet closes after the frame that released it.

## v1.3.2

December 17, 2026

Channel points rewards that have a description work again, creator goals show up as soon as you open a channel, and you can share your sub anniversary right from chat.

### New

- **Share your sub anniversary from chat:** when Twitch lets you share your resub, a card shows just above the message field. Tap “Share” to send it, with Twitch emotes in your message if you want. Close it with the cross and it stays closed for that resub.

### Improvements

- Creator goals show as soon as you open a channel, on one compact line above chat with their progress bar.
- When a goal is reached, a short notice says so instead of a window covering the stream. Tap “Details” on it, or tap the goal, to see more.
- Goals follow the community highlights setting: turn it off and they’re hidden too.
- Bits goals are now called “Bits goal”.
- The channel points list now says why a reward can’t be redeemed: paused, not enough points (with how many you’re missing), on cooldown with a countdown, or sold out for this stream.
- After you redeem a reward, the result shows above the channel points list instead of behind it, and the reward shows a spinner while Twitch answers.
- When Twitch refuses a reward or an emote unlock, ONSET says why in plain words instead of showing Twitch’s error code. If the streamer just changed the reward, the list reloads on its own.
- When you redeem a reward, the streamer’s instructions show above the message field.
- When Twitch refuses a channel points action even through your connected Twitch session, ONSET says so and tells you to try again in a few minutes, instead of asking you to connect a session you already have. If your session expired, a button lets you reconnect it, after a bet too.
- If you’re logged in but your channel points balance doesn’t show, ONSET now tells you to log out and log in again, instead of asking you to log in.
- Typing @ in chat suggests the streamer first, even before they’ve written anything.
- In the light theme, text on buttons and switches in the accent colour is now dark, so it’s easier to read.
- The cross on goals and the resub card, the @ suggestions and the channel points button are easier to tap.

### Fixes

- Rewards that have a description no longer fail with a “properties_mismatch” error, with or without a message to type.
- The connection that brings polls, predictions, goals and channel points updates no longer gets cut by Twitch over and over.
- A reward on cooldown is no longer shown as sold out.
- The goal-reached notice no longer shows up for goals that were reached long before you opened the channel.
- A creator goal that ends now leaves the screen, even when Twitch doesn’t send its final numbers.
- A long resub message with emojis is no longer cut in the middle of an emoji.
- With a chat delay already on when you open a stream, chat no longer stays empty.
- 7TV name paints, badges and personal emotes show again in busy chats.
- When the channel’s Twitch badges fail to load, the emote refresh button still works and new 7TV and BTTV emotes keep arriving live.
- Emote suggestions no longer lag one keystroke behind after a mention.
- A goal reached before you opened the channel no longer pops back on its next update, and a goal the streamer raises shows again.
- A reward on cooldown no longer shows as sold out when your phone’s clock is a little ahead.

## v1.3.1

December 15, 2026

Chat can now hide its system lines, and the accent colour you pick reaches the whole app. Video also stays smooth under the player controls.

### New

- **Hide system messages** in `Settings › Chat › Alerts`: hides the chat’s connection, reconnection and welcome lines, and Drops announcements. Errors still show.

### Improvements

- Video stays smooth while the player controls are on screen.
- When chat reconnects, it no longer reloads every emote and badge, so it comes back faster and doesn’t post a second welcome line.

### Fixes

- The accent colour you pick now shows on every button, switch, loading spinner and highlight, in both themes.
- In the light theme, text and badges on a custom accent colour stay readable.
- Chat no longer drops a message that arrives at the same moment as Twitch’s connection check.
- Videos that Twitch is still processing show ONSET’s placeholder instead of a broken thumbnail.
- [Android] When you leave a stream or close the app, the player lets go of the video cleanly, which prevents a rare crash in the background.
- With crash reports on, a dropped internet connection is no longer sent as a crash.

## v1.3.0

December 11, 2026

Moderating from chat is quicker: swipe a message to act on it, see which moderator did what, and read a viewer’s history in the channel.

### New

- **Swipe to moderate:** as a moderator, swipe a message left to delete it, or right to time out its author.
  - Pick the timeout length in the mod tools, or turn swiping off there.
  - After a timeout, tap “Undo” to lift it.
  - Chat holds still while you swipe, so the message stays under your finger.
  - A tip in the message’s long-press menu shows both swipes until your first one.
- The long-press menu of a message now lets moderators ban its author, with an optional reason, or time them out for the length they pick.
- **Moderator names:** above a moderated message, moderators see who acted on it, like “Deleted by Mira”, “Timed out for 10 min by Mira”, or “Banned by Mira”, with the reason when one was given.
- **Viewer history:** on a viewer’s card, moderators can scroll back through the messages they sent in this channel, and see how many messages, timeouts, and bans they have there.
  - It uses the Twitch session from `Settings › Account`.
- **Times on the user card** in `Settings › Chat`: messages on a viewer’s card show when they were sent, with the date between days.

### Improvements

- When a moderator times out or bans someone whose message is still in chat, the name above that message replaces Twitch’s separate line.
- Clearing the chat shows one line that names the moderator.

### Fixes

- A moderator action you take no longer shows up two or three times in chat.

## v1.2.0

November 28, 2026

Live video stays closer to live, chat lines up with the stream more precisely, and the app runs smoother.

### New

- **Chat margin** in `Settings › Chat`: hold chat a little longer than the video is behind live, so messages never arrive before the moment they react to.
- [Android] The video stats now count slow frames.

### Improvements

- [Android] After the video stalls, the delay now returns to its target on its own.
- [Android] The sound no longer cuts out while the video catches up with live.
- Chat is now synced to the stream to the tenth of a second.
- Player buttons respond instantly in landscape.
- The player settings sheet opens without stutter.
- The blurred glass effect pauses while a sheet or page covers it, saving work.
- Images use less memory and load faster, especially on phones with little memory.
- Smoother scrolling in chat, whispers, and profiles.

### Fixes

- Lists no longer stop loading or repeat channels when Twitch sends duplicate pages.
- A profile stays on screen when reloading it fails.
- Live channel updates keep reconnecting after a long loss of connection.
- Rows, pills, and banners fit on small phones with large text.

## v1.1.0

November 1, 2026

ONSET now speaks French, and the chat keyboard opens smoothly.

### New

- **French:** the whole app is available in French. Pick English or French on first launch, or anytime in `Settings › General`.

### Improvements

- The keyboard now slides up smoothly when you tap the chat field, with less work for the app on every frame.
- Clearer, more consistent English across the app.

### Fixes

- Tapping a name on some older chat lines no longer closes the app.

## v1.0.0

October 29, 2026

The first release of ONSET: a new design for phones and tablets, and live video with far less delay.

### New

- [Android] **Low-latency player:** streams play in the Amazon IVS player, built on the same video technology as Twitch, and the latency shows in the player.
  - Turn it off in `Settings › Video` to use the Twitch web player.
- **Noir & Signal:** every screen redesigned, with its own layout on tablets.
- Home, Browse, Activity, and Profile in one navigation bar, with Following, Live, and Clips on Home.
- A first-launch setup: log in with Twitch, then pick a theme and an accent color.
- Raids: an incoming raid is pinned above chat, and an outgoing raid shows where the channel is heading.

### Improvements

- **Celebrations on video** in `Settings › Chat`: play them over the video, or keep it clear with a line in chat.
- Settings were reorganized: Notifications has its own page, and About is now at the end of Other.

### Fixes

- On tablets, the video takes the whole column again when the info area under it has no room.
