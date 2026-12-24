// Translations in every locale name the product "Chatwoot". Swapping the name as
// messages are rendered brands them all without editing Crowdin-managed files.
// Technical identifiers such as X-Chatwoot-* headers are left alone.
const PRODUCT_NAME = /(?<!-)\bChatwoot\b/g;

export const applyBrandName = message => {
  const installationName = window.globalConfig?.INSTALLATION_NAME;
  if (typeof message !== 'string' || !installationName) return message;

  return message.replace(PRODUCT_NAME, installationName);
};
