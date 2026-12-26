import { nextTick } from 'vue';
import { createI18n } from 'vue-i18n';
import languagesConfig from '../../../../../config/initializers/languages.rb?raw';
import initialMessages, {
  lazyLocales,
  loadLocaleMessages,
  loadMessagesOnLocaleChange,
} from '../index';

const bundles = import.meta.glob('../bundles/*.js', {
  eager: true,
  import: 'default',
});
const localeFiles = import.meta.glob('../locale/*/*.json', {
  eager: true,
  import: 'default',
});

const createDashboardI18n = () =>
  createI18n({
    legacy: false,
    locale: 'en',
    fallbackLocale: 'en',
    messages: initialMessages,
  });

describe('dashboard i18n', () => {
  it('has a bundle for exactly the locales enabled in the backend', () => {
    const enabledLocales = Array.from(
      languagesConfig.matchAll(/iso_639_1_code: '([^']+)', enabled: true/g),
      match => match[1]
    );

    expect(['en', ...lazyLocales].sort()).toEqual(enabledLocales.sort());
  });

  it('merges every file of a bundled locale without overwriting a key', () => {
    Object.entries(localeFiles).forEach(([path, translations]) => {
      const messages = bundles[`../bundles/${path.split('/')[2]}.js`];
      if (!messages) return;

      Object.entries(translations).forEach(([key, value]) => {
        expect(messages[key], `${path} ${key}`).toEqual(value);
      });
    });
  });

  it('ships only English with the app', () => {
    expect(Object.keys(initialMessages)).toEqual(['en']);
  });

  it('loads the messages of a locale when it is selected', async () => {
    const i18n = createDashboardI18n();
    const { t, locale, availableLocales } = i18n.global;
    const stopWatching = loadMessagesOnLocaleChange(i18n);
    const english = t('LOGIN.TITLE');
    expect(availableLocales).toEqual(['en']);

    locale.value = 'fr';
    await nextTick();
    expect(t('LOGIN.TITLE')).toBe(english);

    await vi.waitFor(() =>
      expect(t('LOGIN.TITLE')).toBe(bundles['../bundles/fr.js'].LOGIN.TITLE)
    );
    expect(t('LOGIN.TITLE')).not.toBe(english);
    stopWatching();
  });

  it('keeps English for a locale without a bundle', async () => {
    const i18n = createDashboardI18n();

    await loadLocaleMessages(i18n, 'xx');
    i18n.global.locale.value = 'xx';

    expect(i18n.global.t('LOGIN.TITLE')).toBe(initialMessages.en.LOGIN.TITLE);
  });
});
