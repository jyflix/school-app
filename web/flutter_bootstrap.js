{{flutter_js}}
{{flutter_build_config}}

// Small screens get the whole page, which also keeps typing clear of the
// on-screen keyboard. Big screens get the app inside a phone.
const phone = document.getElementById('phone');
const framed = getComputedStyle(phone).position === 'relative';
const place = framed ? { hostElement: document.getElementById('app') } : {};

// The app comes up over the picture that was there while it loaded.
async function showApp() {
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const app = place.hostElement ?? document.querySelector('flutter-view');
  await app?.animate({ opacity: [0, 1] }, calm ? 0 : 250).finished;
  document.getElementById('dawn')?.remove();
}

_flutter.loader.load({
  config: place,
  onEntrypointLoaded: async (engine) => {
    const app = await engine.initializeEngine(place);
    addEventListener('flutter-first-frame', showApp, { once: true });
    await app.runApp();
  },
});
