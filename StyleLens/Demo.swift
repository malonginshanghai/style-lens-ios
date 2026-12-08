import Foundation

enum Demo {
    static func report(_ l: Language) -> Report {
        let vogue = Source(title: "Teen Vogue", url: "https://www.teenvogue.com/story/margot-robbie-barbie-press-looks")
        let tatler = Source(title: "Tatler", url: "https://www.tatlerasia.com/style/fashion/margot-robbie-barbie-looks")
        let gold = Source(title: "Golden Globes", url: "https://goldenglobes.com/person/margot-robbie/")
        let listing = Source(title: "Wayward Debutante", url: "https://wayward-debutante.com/products/gianni-versace-leather-gold-skirt")
        let archive = l.text("1994 秋冬档案系列", "Fall/Winter 1994 archive")
        let person = Profile(name: l.text("玛格特·罗比", "Margot Robbie"),
                             summary: l.text("澳大利亚演员与制片人。代表作包括《芭比》《我，花样女王》和《华尔街之狼》。", "Australian actor and producer known for Barbie, I, Tonya and The Wolf of Wall Street."),
                             evidence: l.text("同场报道记录了 2023 年悉尼《芭比》粉丝活动中的粉色套装。", "Public coverage shows the same pink outfit at the 2023 Sydney Barbie fan event."),
                             sources: [gold, vogue])
        let garments = [
            Garment(region: .top, name: l.text("粉色绞花高领毛衣", "Pink cable-knit turtleneck"), brand: "Versace", model: archive, match: .exact,
                    evidence: l.text("粉色短款针织和绞花纹理与同场报道一致。", "The cropped pink knit and cable pattern match the event coverage."),
                    sources: [vogue, tatler], price: nil),
            Garment(region: .bottom, name: l.text("金属粉色百褶短裙", "Metallic pink pleated miniskirt"), brand: "Versace", model: archive, match: .exact,
                    evidence: l.text("宽裙褶与金属质感可以从同场照片核对。", "The wide pleats and metallic finish are visible in event photos."),
                    sources: [vogue, tatler], price: nil),
            Garment(region: .bottom, name: l.text("金色压纹皮革短裙", "Gold embossed leather miniskirt"), brand: "Gianni Versace", model: archive, match: .similar,
                    evidence: l.text("同季的金色款。历史报价来自标记售罄的商品页。", "Gold style from the same season. The listing is marked sold out."),
                    sources: [listing], price: Quote(value: 1500, currency: "USD", kind: "historical", source: listing))
        ]
        return Report(profile: person, items: garments)
    }
}
