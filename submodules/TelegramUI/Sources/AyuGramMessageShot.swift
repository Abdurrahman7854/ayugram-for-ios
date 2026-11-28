import Foundation
import UIKit
import SwiftSignalKit
import Display
import TelegramCore
import TelegramPresentationData
import AccountContext
import ChatControllerInteraction
import TelegramUIPreferences
import ChatMessageItem
import ChatMessageBubbleContentNode
import ChatMessageItemCommon
import ChatMessageItemView
import AsyncDisplayKit

private let ayuGramMessageShotBranding = "AyuGram"

public func ayuGramTakeMessageShot(
    context: AccountContext,
    message: EngineRawMessage,
    present: @escaping (ViewController) -> Void,
    share: @escaping (UIViewController) -> Void
) {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }

    // Create a snapshot of the message
    let shotView = AyuGramMessageShotView(
        message: message,
        presentationData: presentationData,
        context: context
    )

    let renderer = UIGraphicsImageRenderer(bounds: shotView.bounds)
    let image = renderer.image { _ in
        shotView.drawHierarchy(in: shotView.bounds, afterScreenUpdates: true)
    }

    // Add branding watermark
    let brandedImage = ayuGramAddBrandingToImage(image, presentationData: presentationData)

    // Show share sheet
    let shareController = ShareController(
        context: context,
        subject: .image(brandedImage),
        externalShare: true,
        updatedPresentationData: context.sharedContext.currentPresentationData.with { $0 }
    )
    shareController.completed = { _ in
    }
    share(shareController)
}

private func ayuGramAddBrandingToImage(_ image: UIImage, presentationData: PresentationData) -> UIImage {
    let brandingHeight: CGFloat = 40
    let newHeight = image.size.height + brandingHeight
    let newSize = CGSize(width: image.size.width, height: newHeight)

    let renderer = UIGraphicsImageRenderer(size: newSize)
    return renderer.image { ctx in
        // Draw original image
        image.draw(in: CGRect(origin: .zero, size: image.size))

        // Draw branding area
        let brandingRect = CGRect(x: 0, y: image.size.height, width: newSize.width, height: brandingHeight)
        let theme = presentationData.theme.theme
        let backgroundColor = theme.chat.message.incoming.bubble.withoutWallpaper.fill.first ?? .white

        ctx.cgContext.setFillColor(backgroundColor.cgColor)
        ctx.cgContext.fill(brandingRect)

        // Draw separator line
        ctx.cgContext.setStrokeColor(theme.chat.message.incoming.bubble.withoutWallpaper.stroke?.cgColor ?? UIColor.separator.cgColor)
        ctx.cgContext.setLineWidth(1.0 / UIScreen.main.scale)
        ctx.cgContext.move(to: CGPoint(x: 0, y: image.size.height))
        ctx.cgContext.addLine(to: CGPoint(x: newSize.width, y: image.size.height))
        ctx.cgContext.strokePath()

        // Draw branding text
        let font = Font.regular(13.0)
        let textColor = theme.chat.message.incoming.primaryTextColor
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: textColor
        ]

        let text = "Shared via \(ayuGramMessageShotBranding)"
        let textSize = text.size(withAttributes: attributes)
        let textRect = CGRect(
            x: (newSize.width - textSize.width) / 2,
            y: image.size.height + (brandingHeight - textSize.height) / 2,
            width: textSize.width,
            height: textSize.height
        )

        text.draw(in: textRect, withAttributes: attributes)
    }
}

private class AyuGramMessageShotView: UIView {
    init(message: EngineRawMessage, presentationData: PresentationData, context: AccountContext) {
        super.init(frame: .zero)

        // Calculate size based on message content
        let maxWidth: CGFloat = 320
        let bubbleWidth = maxWidth - 32

        // Create a message bubble view
        let bubbleView = AyuGramMessageBubbleView(
            message: message,
            presentationData: presentationData,
            context: context,
            maxWidth: bubbleWidth
        )

        addSubview(bubbleView)

        // Calculate frame
        let bubbleSize = bubbleView.systemLayoutSizeFitting(
            CGSize(width: bubbleWidth, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )

        let padding: CGFloat = 16
        let totalWidth = bubbleSize.width + padding * 2
        let totalHeight = bubbleSize.height + padding * 2

        frame = CGRect(x: 0, y: 0, width: totalWidth, height: totalHeight)
        bubbleView.frame = CGRect(x: padding, y: padding, width: bubbleSize.width, height: bubbleSize.height)

        backgroundColor = presentationData.theme.theme.chat.message.incoming.bubble.withoutWallpaper.fill.first
        layer.cornerRadius = 16
        layer.masksToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private class AyuGramMessageBubbleView: UIView {
    init(message: EngineRawMessage, presentationData: PresentationData, context: AccountContext, maxWidth: CGFloat) {
        super.init(frame: .zero)

        let theme = presentationData.theme.theme
        let isOutgoing = !message.flags.contains(.Incoming)
        let bubbleColor = isOutgoing ? theme.chat.message.outgoing.bubble.withoutWallpaper.fill.first ?? .blue : theme.chat.message.incoming.bubble.withoutWallpaper.fill.first ?? .white
        let textColor = isOutgoing ? theme.chat.message.outgoing.primaryTextColor : theme.chat.message.incoming.primaryTextColor

        backgroundColor = bubbleColor
        layer.cornerRadius = 16
        layer.masksToBounds = true

        // Add message text
        if !message.text.isEmpty {
            let textLabel = UILabel()
            textLabel.numberOfLines = 0
            textLabel.font = Font.regular(15.0)
            textLabel.textColor = textColor
            textLabel.text = message.text
            textLabel.translatesAutoresizingMaskIntoConstraints = false
            addSubview(textLabel)

            NSLayoutConstraint.activate([
                textLabel.topAnchor.constraint(equalTo: topAnchor, constant: 12),
                textLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
                textLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
                textLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12)
            ])
        }

        // Add media placeholder if needed
        for media in message.engineMedia {
            switch media {
            case .image:
                let imageView = UIImageView()
                imageView.contentMode = .scaleAspectFill
                imageView.clipsToBounds = true
                imageView.layer.cornerRadius = 8
                imageView.backgroundColor = UIColor.gray.withAlphaComponent(0.3)
                imageView.translatesAutoresizingMaskIntoConstraints = false
                addSubview(imageView)

                NSLayoutConstraint.activate([
                    imageView.topAnchor.constraint(equalTo: topAnchor, constant: 12),
                    imageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
                    imageView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
                    imageView.heightAnchor.constraint(equalToConstant: 200),
                    imageView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12)
                ])
                break
            case .file(let file):
                if file.isVideo {
                    let imageView = UIImageView()
                    imageView.contentMode = .scaleAspectFill
                    imageView.clipsToBounds = true
                    imageView.layer.cornerRadius = 8
                    imageView.backgroundColor = UIColor.gray.withAlphaComponent(0.3)
                    imageView.translatesAutoresizingMaskIntoConstraints = false
                    addSubview(imageView)

                    // Add play icon
                    let playIcon = UIImageView(image: UIImage(systemName: "play.circle.fill")?.withTintColor(.white, renderingMode: .alwaysOriginal))
                    playIcon.translatesAutoresizingMaskIntoConstraints = false
                    addSubview(playIcon)

                    NSLayoutConstraint.activate([
                        imageView.topAnchor.constraint(equalTo: topAnchor, constant: 12),
                        imageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
                        imageView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
                        imageView.heightAnchor.constraint(equalToConstant: 200),
                        imageView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
                        playIcon.centerXAnchor.constraint(equalTo: imageView.centerXAnchor),
                        playIcon.centerYAnchor.constraint(equalTo: imageView.centerYAnchor),
                        playIcon.widthAnchor.constraint(equalToConstant: 60),
                        playIcon.heightAnchor.constraint(equalToConstant: 60)
                    ])
                    break
                } else if file.isSticker {
                    let imageView = UIImageView()
                    imageView.contentMode = .scaleAspectFit
                    imageView.clipsToBounds = true
                    imageView.translatesAutoresizingMaskIntoConstraints = false
                    addSubview(imageView)

                    NSLayoutConstraint.activate([
                        imageView.topAnchor.constraint(equalTo: topAnchor, constant: 12),
                        imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
                        imageView.widthAnchor.constraint(lessThanOrEqualToConstant: 200),
                        imageView.heightAnchor.constraint(lessThanOrEqualToConstant: 200),
                        imageView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12)
                    ])
                    break
                }
            default:
                break
            }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}