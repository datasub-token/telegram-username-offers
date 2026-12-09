# Username and Number Offers for Telegram iOS

Make an offer for any collectible username or anonymous number, even one that is not for sale. Tap the username or the +888 number on someone's profile and its sheet shows **Offer to Buy**. Enter an amount in Grams and how long the offer stands, send it, and the chat with the owner opens. The owner accepts from the offer's message, confirms the sale, and the username or number moves to you while the Grams, less the fee, go to them.

[![The chat with the username's owner: the conversation, then the offer card for @monk](Media/preview.png)](Media/demo.mp4)

▶︎ [Media/demo.mp4](Media/demo.mp4) — the concept, animated (18 s), shown on a username; a number takes the same path.

## Why

A collectible username or an anonymous number can only change hands when its owner lists it on Fragment. When someone wants one that is not listed, the only way is a private message, a price agreed in words and a transfer that one side has to trust.

Telegram already has the whole flow for gifts: Offer to Buy with an amount and a duration, the offer as a message with Accept and Reject, and Confirm Sale. This brings that flow to usernames and numbers, paid in Grams from the built-in wallet, the way an on-chain gift offer is.

## What it does

- **Offer to Buy on the item's sheet.** For a username or a +888 number that belongs to someone else, the sheet's main button becomes Offer to Buy and Learn More moves to the plain button under it. Your own items keep Learn More with Copy Link or Copy Number, and so do bots'.
- **The offer.** The same sheet as a gift's on-chain offer: Offer to Buy, an amount in Grams, the dollar value next to it, "Enter the number of Grams you'd like to offer for @monk" (or for "+888 0123 4567"), then what the owner will receive after the 2 % fee, the offer's duration and an Offer button with the amount. The wallet's balance sits above the sheet, and an amount above it shows the deposit link.
- **The chat opens.** Once the offer is sent, the sheet closes and the chat with the owner opens, as it does after an offer for a gift.
- **Confirm Sale.** For the owner, Accept on the offer asks to confirm: the item's tile (the username's or the number's icon from its sheet), an arrow, the buyer's photo, and "Do you want to sell @monk to David for 300,000 Grams? You'll receive 294,000 Grams after fees."

## How it works

| Piece | Where |
| --- | --- |
| The button on the item's sheet | `CollectibleItemInfoScreen.swift` |
| What an offer is for, opening it, sending it, the chat afterwards, accepting, Confirm Sale | `CollectibleItemOffer.swift` (new) |
| The offer's sheet | `StarsWithdrawalScreen.swift` (new mode `collectibleOffer`) |
| The way in from other modules | `AccountContext.swift`, `SharedAccountContext.swift` |

- **One path for both kinds.** `CollectibleOfferItem` is a username or a number, the two kinds the collectible sheet already shows. It gives the item's name as the app writes it ("@monk", the number through `formatPhoneNumber`) and its icon (`anim_collectible_username`, `anim_collectible_generic`); everything after that is the same for both.
- **Reuse.** Nothing is drawn anew. The offer is a new mode of `StarsWithdrawScreen` that behaves as `starGiftOnchainOffer` does (Grams only, the wallet's balance above the sheet, the bounds of 1 to 1,000,000 Grams, the owner's share after the fee) and names the item where the gift's title stood. Confirm Sale is `AlertScreen` with `AlertTransferHeaderComponent` and the gift offer's own strings. No new strings.
- **Who sees the button.** Someone else's item only: the sheet's owner is a person, not a bot, and not you.
- **The server.** `sendCollectibleItemOffer` and `acceptCollectibleItemOffer` stand in for the requests a real version needs, the counterparts of `payments.sendStarGiftOffer` and of accepting a gift's offer. A real version would hold the Grams until the offer is answered or expires, post the offer as a message action like the gift's `starGiftPurchaseOffer`, and move the item on Fragment's side once it is accepted.

## Repository

| Path | What |
| --- | --- |
| `changes.patch` | The whole feature as one patch for Telegram-iOS: 6 files, +326 −17 |
| `Sources/` | The new file from the patch, for reading |
| `Media/demo.mp4` | The concept, animated |

## Changes

| File | Change |
| --- | --- |
| `submodules/TelegramUI/Components/Settings/CollectibleItemInfoScreen/Sources/CollectibleItemOffer.swift` | New: what an offer is for, opening and sending it, accepting it, Confirm Sale |
| `submodules/TelegramUI/Components/Settings/CollectibleItemInfoScreen/Sources/CollectibleItemInfoScreen.swift` | Offer to Buy and Learn More for someone else's username or number |
| `submodules/TelegramUI/Components/Settings/CollectibleItemInfoScreen/BUILD` | The alert's and the avatar's modules |
| `submodules/TelegramUI/Components/Stars/StarsWithdrawalScreen/Sources/StarsWithdrawalScreen.swift` | The `collectibleOffer` mode |
| `submodules/AccountContext/Sources/AccountContext.swift` | `StarsWithdrawalScreenSubject.collectibleOffer` |
| `submodules/TelegramUI/Sources/SharedAccountContext.swift` | The subject to the mode |

## Trying it

This is a change to the Telegram-iOS source tree, not a standalone app. Apply the patch to a checkout of [TelegramMessenger/Telegram-iOS](https://github.com/TelegramMessenger/Telegram-iOS) (made against `master` at `4334a025cf`, 30 Nov 2026) and build the app as usual:

```sh
git apply changes.patch
```

Open the profile of someone who owns a collectible username or a +888 number, tap it and choose Offer to Buy.

## Limitations

- **The code has not been compiled.** It was written against the source and checked by reading, but it has not been built or run; expect small fixes before it compiles.
- **There is no server side.** Sending and accepting wait a moment and succeed. No Grams are held or paid and nothing reaches the owner.
- **The offer's message is not drawn.** The card with Accept and Reject needs a message action from the server, which `ChatMessageGiftOfferBubbleContentNode` would draw as it draws a gift's offer. Confirm Sale is written, but until that card exists nothing opens it.
- **A number the owner signs in with.** Selling it would first need the owner to move their account to another number. That step belongs to the server and is not shown.
- **The fee is assumed.** 2 %, the default of an on-chain gift sale.
- **The demo is a concept render.** The screens are rebuilt from the app's source in an animation engine; the conversation in the chat is made up. It shows a username; a number is not animated.

## License

Telegram-iOS is distributed under the GNU General Public License v2.0, and so is this patch. See [LICENSE](LICENSE).
