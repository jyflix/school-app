{{flutter_js}}
{{flutter_build_config}}

// Small screens get the whole page, which also keeps typing clear of the
// on-screen keyboard. Big screens get the app inside a phone.
const phone = document.getElementById('phone');
const framed = getComputedStyle(phone).position === 'relative';

_flutter.loader.load({
  config: framed ? { hostElement: phone } : {},
  onEntrypointLoaded: async (engine) => {
    const app = await engine.initializeEngine(framed ? { hostElement: phone } : {});
    addEventListener('flutter-first-frame', () => document.getElementById('dawn')?.remove(), { once: true });
    await app.runApp();
  },
});
