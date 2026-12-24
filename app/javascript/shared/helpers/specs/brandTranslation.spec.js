import { createI18n } from 'vue-i18n';
import { applyBrandName } from '../brandTranslation';

describe('applyBrandName', () => {
  beforeEach(() => {
    window.globalConfig = { INSTALLATION_NAME: 'MojaInbox' };
  });

  afterEach(() => {
    delete window.globalConfig;
  });

  it('brands messages rendered through vue-i18n', () => {
    const { t } = createI18n({
      legacy: false,
      locale: 'en',
      messages: {
        en: { TITLE: 'Login to Chatwoot', LEAD: "{name}'s Chatwoot" },
      },
      postTranslation: applyBrandName,
    }).global;

    expect(t('TITLE')).toBe('Login to MojaInbox');
    expect(t('LEAD', { name: 'Asha' })).toBe("Asha's MojaInbox");
  });

  it('leaves links and technical identifiers unchanged', () => {
    const message = 'https://www.chatwoot.com X-Chatwoot-Signature ChatwootSDK';
    expect(applyBrandName(message)).toBe(message);
  });

  it('keeps the message when no installation name is configured', () => {
    window.globalConfig = {};
    expect(applyBrandName('Login to Chatwoot')).toBe('Login to Chatwoot');
  });
});
