import Foundation
import UIKit
import Display
import ComponentFlow
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import AccountContext
import TelegramStringFormatting
import AlertComponent
import AlertTransferHeaderComponent
import AvatarComponent
import LottieComponent

// Offers on collectible usernames.
//
// A username someone owns does not have to be for sale to get an offer. Its sheet shows "Offer to Buy" next to "Learn
// More"; the offer is an amount in Grams from the built-in wallet and how long it stands, entered on the same sheet as
// a gift's on-chain offer (`StarsWithdrawScreen.Mode.collectibleOffer`). Once it is sent, the chat with the owner opens,
// as after an offer for a gift. The owner answers from the offer's message: Accept asks to confirm the sale
// (`collectibleUsernameOfferAlertController`), and the username moves to the buyer while the Grams, less the fee, go to
// the owner.
//
// The server side does not exist yet. `sendCollectibleUsernameOffer` and `acceptCollectibleUsernameOffer` stand in for
// the requests it would need (the counterparts of `payments.sendStarGiftOffer` and of accepting a gift's offer).

/// The fee taken from the seller of a username sold through an offer, in basis points: the 2 % of an on-chain gift sale.
private let collectibleUsernameOfferFeeBps: Int64 = 200

/// Opens "Offer to Buy" for `username` (without the "@"), owned by `owner`. Once the offer is sent, the sheet closes
/// and the chat with the owner opens, the way it does after an offer for a gift (`GiftViewScreen`'s `openPeer`).
func openCollectibleUsernameOffer(context: AccountContext, username: String, owner: EnginePeer, navigationController: NavigationController) {
    let offerController = context.sharedContext.makeStarsWithdrawalScreen(context: context, subject: .collectibleOffer(username: username, completion: { [weak navigationController] amount, duration, done in
        let _ = (sendCollectibleUsernameOffer(context: context, username: username, ownerId: owner.id, amount: amount, duration: duration)
        |> deliverOnMainQueue).startStandalone(error: { _ in
            done(false)
        }, completed: {
            done(true)

            guard let navigationController else {
                return
            }
            Queue.mainQueue().after(0.4, {
                context.sharedContext.navigateToChatController(NavigateToChatControllerParams(
                    navigationController: navigationController,
                    chatController: nil,
                    context: context,
                    chatLocation: .peer(owner),
                    subject: nil,
                    botStart: nil,
                    updateTextInputState: nil,
                    keepStack: .always,
                    useExisting: true,
                    purposefulAction: nil,
                    scrollToEndIfExists: false,
                    activateMessageSearch: nil,
                    animated: true
                ))
            })
        })
    }))
    navigationController.pushViewController(offerController)
}

public enum CollectibleUsernameOfferError {
    case generic
}

/// Sends an offer of `amount` nanotons for `username` to its owner, standing for `duration` seconds. A stand-in: there is
/// no such request in the API yet. It would hold the Grams in the buyer's wallet until the offer is answered or expires,
/// and post the offer's message in the chat with the owner.
func sendCollectibleUsernameOffer(context: AccountContext, username: String, ownerId: EnginePeer.Id, amount: Int64, duration: Int32) -> Signal<Never, CollectibleUsernameOfferError> {
    let _ = context
    let _ = (username, ownerId, amount, duration)
    return Signal<Never, CollectibleUsernameOfferError>.complete()
    |> delay(0.6, queue: Queue.mainQueue())
}

/// Accepts an offer for `username`: the username moves to the buyer, the Grams less the fee to the owner's wallet. A
/// stand-in, as `sendCollectibleUsernameOffer`.
public func acceptCollectibleUsernameOffer(context: AccountContext, username: String, buyerId: EnginePeer.Id) -> Signal<Never, CollectibleUsernameOfferError> {
    let _ = context
    let _ = (username, buyerId)
    return Signal<Never, CollectibleUsernameOfferError>.complete()
    |> delay(0.6, queue: Queue.mainQueue())
}

/// "Confirm Sale" for an offer on the owner's username, opened by Accept on the offer's message: the username's tile, an
/// arrow, the buyer's photo, and the gift offer's own text ("Do you want to sell **@monk** to … for **300,000 Grams**?
/// You'll receive **294,000 Grams** after fees.").
public func collectibleUsernameOfferAlertController(
    context: AccountContext,
    updatedPresentationData: (initial: PresentationData, signal: Signal<PresentationData, NoError>)?,
    username: String,
    buyer: EnginePeer,
    amount: Int64,
    commit: @escaping () -> Void
) -> ViewController {
    let presentationData = updatedPresentationData?.initial ?? context.sharedContext.currentPresentationData.with { $0 }
    let strings = presentationData.strings

    let priceString = formatTonAmountText(amount, dateTimeFormat: presentationData.dateTimeFormat, formatString: strings.Currency_Grams)
    let fee = amount / 10_000 * collectibleUsernameOfferFeeBps
    let finalPriceString = formatTonAmountText(max(0, amount - fee), dateTimeFormat: presentationData.dateTimeFormat, maxDecimalPositions: 3, formatString: strings.Currency_Grams)
    let text = strings.Chat_GiftPurchaseOffer_AcceptConfirmation_Text("@\(username)", buyer.displayTitle(strings: strings, displayOrder: presentationData.nameDisplayOrder), priceString, finalPriceString).string

    var content: [AnyComponentWithIdentity<AlertComponentEnvironment>] = []
    content.append(AnyComponentWithIdentity(
        id: "header",
        component: AnyComponent(
            AlertTransferHeaderComponent(
                fromComponent: AnyComponentWithIdentity(id: "username", component: AnyComponent(
                    CollectibleUsernameIconComponent(color: presentationData.theme.list.itemCheckColors.fillColor)
                )),
                toComponent: AnyComponentWithIdentity(id: "avatar", component: AnyComponent(
                    AvatarComponent(
                        context: context,
                        theme: presentationData.theme,
                        peer: buyer
                    )
                )),
                type: .transfer
            )
        )
    ))
    content.append(AnyComponentWithIdentity(
        id: "title",
        component: AnyComponent(
            AlertTitleComponent(title: strings.Chat_GiftPurchaseOffer_AcceptConfirmation_Title)
        )
    ))
    content.append(AnyComponentWithIdentity(
        id: "text",
        component: AnyComponent(
            AlertTextComponent(content: .plain(text))
        )
    ))

    let updatedPresentationDataSignal = updatedPresentationData?.signal ?? context.sharedContext.presentationData
    return AlertScreen(
        configuration: AlertScreen.Configuration(actionAlignment: .vertical, dismissOnOutsideTap: true, allowInputInset: false),
        content: content,
        actions: [
            .init(title: strings.Chat_GiftPurchaseOffer_AcceptConfirmation_Confirm, type: .default, action: {
                commit()
            }),
            .init(title: strings.Common_Cancel)
        ],
        updatedPresentationData: (initial: presentationData, signal: updatedPresentationDataSignal)
    )
}

/// The username's tile in the alert's header: the collectible sheet's icon (`anim_collectible_username` on the accent
/// colour) at the header's 60 points.
private final class CollectibleUsernameIconComponent: Component {
    let color: UIColor

    init(color: UIColor) {
        self.color = color
    }

    static func ==(lhs: CollectibleUsernameIconComponent, rhs: CollectibleUsernameIconComponent) -> Bool {
        return lhs.color == rhs.color
    }

    final class View: UIView {
        private let icon = ComponentView<Empty>()

        func update(component: CollectibleUsernameIconComponent, availableSize: CGSize, state: EmptyComponentState, environment: Environment<Empty>, transition: ComponentTransition) -> CGSize {
            let size = CGSize(width: 60.0, height: 60.0)

            self.backgroundColor = component.color
            self.layer.cornerRadius = 16.0
            self.layer.cornerCurve = .continuous

            let iconSize = self.icon.update(
                transition: transition,
                component: AnyComponent(LottieComponent(
                    content: LottieComponent.AppBundleContent(name: "anim_collectible_username"),
                    loop: false
                )),
                environment: {},
                containerSize: CGSize(width: 48.0, height: 48.0)
            )
            if let iconView = self.icon.view {
                if iconView.superview == nil {
                    self.addSubview(iconView)
                }
                transition.setFrame(view: iconView, frame: CGRect(origin: CGPoint(x: floor((size.width - iconSize.width) * 0.5), y: floor((size.height - iconSize.height) * 0.5)), size: iconSize))
            }
            return size
        }
    }

    func makeView() -> View {
        return View(frame: CGRect())
    }

    func update(view: View, availableSize: CGSize, state: EmptyComponentState, environment: Environment<Empty>, transition: ComponentTransition) -> CGSize {
        return view.update(component: self, availableSize: availableSize, state: state, environment: environment, transition: transition)
    }
}
