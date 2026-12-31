# Credits and provenance

- [Stageshow](https://github.com/benjitaylor/skills/tree/299140fafd08df55a9c234e610c3f64af3f45531/stageshow) by Benji Taylor provides the stage, cursor, measurement and clock used for the desk film. The included subset carries its [MIT licence](portfolio/stage/kit/LICENSE). The composition adapts the close-up example.
- [Philips Hue HTTPS guidance](https://developers.meethue.com/develop/application-design-guidance/using-https/) describes bridge authentication. The two public certificates in [hue.pem](Resources/hue.pem) were taken from [OpenHue’s published certificate bundle](https://github.com/openhue/openhue-go/blob/main/certs.go). These are public trust anchors. No private key is included.
- The [off](Resources/lamp-off.webp), [warm](Resources/lamp-lit.webp) and [cool](Resources/lamp-cool.webp) LIANTRAL renders come from Luke Carr’s Office Lamp portfolio project. [Lamp.swift](Sources/Lamp.swift) uses them for the app icon and live preview. The desk film combines the same renders with simulated lighting. Platform symbols and cursors are rendered by macOS.
- Office Lamp is an independent project. Philips Hue and macOS belong to their respective owners.
