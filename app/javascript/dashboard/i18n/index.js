import { watch } from 'vue';
import en from './bundles/en';

// Each locale enabled in config/initializers/languages.rb has a file in ./bundles.
// A locale enabled there but missing here renders in English until its file is added.
// English ships with the app as the fallback; the rest are downloaded when selected.
const localeBundles = import.meta.glob(['./bundles/*.js', '!./bundles/en.js'], {
  import: 'default',
});

export const lazyLocales = Object.keys(localeBundles).map(path =>
  path.replace('./bundles/', '').replace('.js', '')
);

export const loadLocaleMessages = async ({ global: composer }, locale) => {
  const loadBundle = localeBundles[`./bundles/${locale}.js`];
  if (!loadBundle || composer.availableLocales.includes(locale)) return;

  composer.setLocaleMessage(locale, await loadBundle());
};

// Components switch language by assigning the i18n locale, so watching it covers
// every one of them. Text stays in English until the messages arrive.
export const loadMessagesOnLocaleChange = i18n =>
  watch(i18n.global.locale, locale => loadLocaleMessages(i18n, locale));

export default { en };
