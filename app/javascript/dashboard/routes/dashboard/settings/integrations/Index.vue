<script setup>
import { useStoreGetters, useStore } from 'dashboard/composables/store';
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useBranding } from 'shared/composables/useBranding';
import { useAccount } from 'dashboard/composables/useAccount';
import { useChannelList } from 'dashboard/composables/useChannelList';
import {
  usePageCommands,
  recordCommands,
} from 'dashboard/modules/command-bar/composables/usePageCommands';
import { frontendURL } from 'dashboard/helper/URLHelper';
import { picoSearch } from '@chatwoot/pico-search';
import ChannelItem from 'dashboard/components/widgets/ChannelItem.vue';
import IntegrationItem from './IntegrationItem.vue';
import SettingsLayout from '../SettingsLayout.vue';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';

const store = useStore();
const getters = useStoreGetters();
const { replaceInstallationName } = useBranding();
const { channelList, enabledFeatures, openChannelSetup } = useChannelList();

const searchQuery = ref('');
const uiFlags = getters['integrations/getUIFlags'];

const integrationList = computed(
  () => getters['integrations/getAppIntegrations'].value
);

const filteredIntegrationList = computed(() => {
  const query = searchQuery.value.trim();
  if (!query) return integrationList.value;
  return picoSearch(integrationList.value, query, ['name', 'description']);
});

const filteredChannelList = computed(() => {
  const query = searchQuery.value.trim();
  if (!query) return channelList.value;
  return picoSearch(channelList.value, query, ['title', 'description']);
});

const hasNoResults = computed(
  () =>
    !!searchQuery.value &&
    !filteredIntegrationList.value.length &&
    !filteredChannelList.value.length
);

onMounted(() => {
  store.dispatch('integrations/get');
});

const { t } = useI18n();
const router = useRouter();
const { accountId } = useAccount();

usePageCommands(() =>
  recordCommands({
    id: 'configure_integration',
    title: t('INTEGRATION_APPS.CONFIGURE'),
    icon: 'i-lucide-settings-2',
    records: integrationList.value,
    label: integration => integration.name,
    run: integration =>
      router.push(
        frontendURL(
          `accounts/${accountId.value}/settings/integrations/${integration.id}`
        )
      ),
  })
);
</script>

<template>
  <SettingsLayout
    :is-loading="uiFlags.isFetching"
    :loading-message="$t('INTEGRATION_SETTINGS.LOADING')"
  >
    <template #header>
      <BaseSettingsHeader
        v-model:search-query="searchQuery"
        :title="$t('INTEGRATION_SETTINGS.HEADER')"
        :description="
          replaceInstallationName($t('INTEGRATION_SETTINGS.DESCRIPTION'))
        "
        :link-text="$t('INTEGRATION_SETTINGS.LEARN_MORE')"
        :search-placeholder="$t('INTEGRATION_SETTINGS.SEARCH_PLACEHOLDER')"
        feature-name="integrations"
      />
    </template>
    <template #body>
      <div class="flex-grow flex-shrink overflow-auto">
        <span
          v-if="hasNoResults"
          class="flex-1 flex items-center justify-center py-20 text-center text-body-main !text-base text-n-slate-11"
        >
          {{ $t('INTEGRATION_SETTINGS.NO_RESULTS') }}
        </span>
        <div v-else class="flex flex-col gap-8">
          <section
            v-if="filteredIntegrationList.length"
            class="flex flex-col gap-4"
          >
            <h2 class="text-heading-2 text-n-slate-12">
              {{ $t('INTEGRATION_SETTINGS.SECTIONS.APPS') }}
            </h2>
            <div class="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
              <IntegrationItem
                v-for="item in filteredIntegrationList"
                :id="item.id"
                :key="item.id"
                :logo="item.logo"
                :name="item.name"
                :description="item.description"
                :enabled="item.enabled"
              />
            </div>
          </section>
          <section
            v-if="filteredChannelList.length"
            class="flex flex-col gap-4"
          >
            <div class="flex flex-col gap-1">
              <h2 class="text-heading-2 text-n-slate-12">
                {{ $t('INTEGRATION_SETTINGS.SECTIONS.CHANNELS') }}
              </h2>
              <p class="mb-0 text-body-main text-n-slate-11">
                {{ $t('INTEGRATION_SETTINGS.SECTIONS.CHANNELS_DESCRIPTION') }}
              </p>
            </div>
            <div class="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
              <ChannelItem
                v-for="channel in filteredChannelList"
                :key="channel.key"
                :channel="channel"
                :enabled-features="enabledFeatures"
                @channel-item-click="openChannelSetup"
              />
            </div>
          </section>
        </div>
      </div>
    </template>
  </SettingsLayout>
</template>
