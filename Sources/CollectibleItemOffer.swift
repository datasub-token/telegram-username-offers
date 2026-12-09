import Foundation
import UIKit
import Display
import ComponentFlow
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import AccountContext
import TelegramStringFormatting
import PhoneNumberFormat
import AlertComponent
import AlertTransferHeaderComponent
import AvatarComponent
import LottieComponent

// Offers on collectible usernames and anonymous numbers.
//
// A username or a +888 number someone owns does not have to be for sale to get an offer. Its sheet shows "Offer to Buy"
// next to "Learn More"; the offer is an amount in Grams from the built-in wallet and how long it stands, entered on the
// same sheet as a gift's on-chain offer (`StarsWithdrawScreen.Mode.collectibleOffer`). Once it is sent, the chat with the
// owner opens, as after an offer for a gift. The owner answers from the offer's message: Accept asks to confirm the sale
// (`collectibleItemOfferAlertController`), and the item moves to the buyer while the Grams, less the fee, go to the owner.
//
// The server side does not exist yet. `sendCollectibleItemOffer` and `acceptCollectibleItemOffer` stand in for the
// requests it would need (the counterparts of `payments.sendStarGiftOffer` and of accepting a gift's offer).

/// What an offer is for: one of the two kinds of collectible the item sheet shows (`CollectibleItemInfoScreenSubject`).
public enum CollectibleOfferItem: Equatable {
    /// A collectible username, without the "@".
    case username(String)
    /// An anonymous number, digits only, as the sheet gets it.
    case phoneNumber(String)

    /// The item as the offer's sheet and the alert name it: "@monk", "+888 0123 4567".
    func title(context: AccountContext) -> String {
        switch self {
        case let .username(username):
            return "@\(username)"
        case let .phoneNumber(phoneNumber):
            return formatPhoneNumber(context: context, number: phoneNumber)
        }
    }

    /// The item sheet's own icon for this kind (`CollectibleItemInfoScreen`, the icon above the title).
    var iconAnimationName: String {
        switch self {
        case .username:
            return "anim_collectible_username"
        case .phoneNumber:
            return "anim_collectible_generic"
        }
    }
}

/// The fee taken from the seller of an item sold through an offer, in basis points: the 2 % of an on-chain gift sale.
private let collectibleItemOfferFeeBps: Int64 = 200

/// Opens "Offer to Buy" for `item`, owned by `owner`. Once the offer is sent, the sheet closes and the chat with the
/// owner opens, the way it does after an offer for a gift (`GiftViewScreen`'s `openPeer`).
func openCollectibleItemOffer(context: AccountContext, item: CollectibleOfferItem, owner: EnginePeer, navigationController: NavigationController) {
    let offerController = context.sharedContext.makeStarsWithdrawalScreen(context: context, subject: .collectibleOffer(title: item.title(context: context), completion: { [weak navigationController] amount, duration, done in
        let _ = (sendCollectibleItemOffer(context: context, item: item, ownerId: owner.id, amount: amount, duration: duration)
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

public enum CollectibleItemOfferError {
    case generic
}

/// Sends an offer of `amount` nanotons for `item` to its owner, standing for `duration` seconds. A stand-in: there is no
/// such request in the API yet. It would hold the Grams in the buyer's wallet until the offer is answered or expires, and
/// post the offer's message in the chat with the owner.
func sendCollectibleItemOffer(context: AccountContext, item: CollectibleOfferItem, ownerId: EnginePeer.Id, amount: Int64, duration: Int32) -> Signal<Never, CollectibleItemOfferError> {
    let _ = context
    let _ = (item, ownerId, amount, duration)
    return Signal<Never, CollectibleItemOfferError>.complete()
    |> delay(0.6, queue: Queue.mainQueue())
}

/// Accepts an offer for `item`: the item moves to the buyer, the Grams less the fee to the owner's wallet. A stand-in, as
/// `sendCollectibleItemOffer`. For a number the owner signs in with, the server would first ask them to move the account
/// to another number before it changes hands.
public func acceptCollectibleItemOffer(context: AccountContext, item: CollectibleOfferItem, buyerId: EnginePeer.Id) -> Signal<Never, CollectibleItemOfferError> {
    let _ = context
    let _ = (item, buyerId)
    return Signal<Never, CollectibleItemOfferError>.complete()
    |> delay(0.6, queue: Queue.mainQueue())
}

/// "Confirm Sale" for an offer on the owner's username or number, opened by Accept on the offer's message: the item's
/// tile, an arrow, the buyer's photo, and the gift offer's own text ("Do you want to sell **@monk** to … for **300,000
/// Grams**? You'll receive **294,000 Grams** after fees.").
public func collectibleItemOfferAlertController(
    context: AccountContext,
    updatedPresentationData: (initial: PresentationData, signal: Signal<PresentationData, NoError>)?,
    item: CollectibleOfferItem,
    buyer: EnginePeer,
    amount: Int64,
    commit: @escaping () -> Void
) -> ViewController {
    let presentationData = updatedPresentationData?.initial ?? context.sharedContext.currentPresentationData.with { $0 }
    let strings = presentationData.strings

    let priceString = formatTonAmountText(amount, dateTimeFormat: presentationData.dateTimeFormat, formatString: strings.Currency_Grams)
    let fee = amount / 10_000 * collectibleItemOfferFeeBps
    let finalPriceString = formatTonAmountText(max(0, amount - fee), dateTimeFormat: presentationData.dateTimeFormat, maxDecimalPositions: 3, formatString: strings.Currency_Grams)
    let text = strings.Chat_GiftPurchaseOffer_AcceptConfirmation_Text(item.title(context: context), buyer.displayTitle(strings: strings, displayOrder: presentationData.nameDisplayOrder), priceString, finalPriceString).string

    var content: [AnyComponentWithIdentity<AlertComponentEnvironment>] = []
    content.append(AnyComponentWithIdentity(
        id: "header",
        component: AnyComponent(
            AlertTransferHeaderComponent(
                fromComponent: AnyComponentWithIdentity(id: "item", component: AnyComponent(
                    CollectibleItemIconComponent(animationName: item.iconAnimationName, color: presentationData.theme.list.itemCheckColors.fillColor)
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

/// The item's tile in the alert's header: the collectible sheet's icon for its kind on the accent colour, at the
/// header's 60 points.
private final class CollectibleItemIconComponent: Component {
    let animationName: String
    let color: UIColor

    init(animationName: String, color: UIColor) {
        self.animationName = animationName
        self.color = color
    }

    static func ==(lhs: CollectibleItemIconComponent, rhs: CollectibleItemIconComponent) -> Bool {
        return lhs.animationName == rhs.animationName && lhs.color == rhs.color
    }

    final class View: UIView {
        private let icon = ComponentView<Empty>()

        func update(component: CollectibleItemIconComponent, availableSize: CGSize, state: EmptyComponentState, environment: Environment<Empty>, transition: ComponentTransition) -> CGSize {
            let size = CGSize(width: 60.0, height: 60.0)

            self.backgroundColor = component.color
            self.layer.cornerRadius = 16.0
            self.layer.cornerCurve = .continuous

            let iconSize = self.icon.update(
                transition: transition,
                component: AnyComponent(LottieComponent(
                    content: LottieComponent.AppBundleContent(name: component.animationName),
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
