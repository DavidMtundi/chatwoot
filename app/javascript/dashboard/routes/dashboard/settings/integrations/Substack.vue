<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { copyTextToClipboard } from 'shared/helpers/clipboard';
import { useAlert } from 'dashboard/composables';
import {
  useFunctionGetter,
  useMapGetter,
  useStore,
} from 'dashboard/composables/store';
import { INBOX_TYPES } from 'dashboard/helper/inbox';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import SettingsLayout from '../SettingsLayout.vue';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';

const INTEGRATION_ID = 'substack';
const FORWARD_STEP = 'FORWARD';
const SETUP_STEPS = ['OPEN', FORWARD_STEP, 'ALLOW', 'TEST'];

const { t } = useI18n();
const store = useStore();

const integration = useFunctionGetter(
  'integrations/getIntegration',
  INTEGRATION_ID
);
const uiFlags = useMapGetter('integrations/getUIFlags');
const inboxes = useMapGetter('inboxes/getInboxes');

const selectedInboxId = ref('');
const showDeleteModal = ref(false);

const isLoaded = computed(() => !!integration.value.id);
const hook = computed(() => integration.value.hooks?.[0]);
const emailInboxes = computed(() =>
  inboxes.value.filter(inbox => inbox.channel_type === INBOX_TYPES.EMAIL)
);
const inboxOptions = computed(() =>
  emailInboxes.value.map(inbox => ({
    value: inbox.id,
    label: inbox.name.includes(inbox.email)
      ? inbox.name
      : `${inbox.name} (${inbox.email})`,
  }))
);
const connectedInbox = computed(() =>
  emailInboxes.value.find(inbox => inbox.id === hook.value?.inbox?.id)
);

const connect = async () => {
  try {
    await store.dispatch('integrations/createHook', {
      app_id: INTEGRATION_ID,
      inbox_id: Number(selectedInboxId.value),
    });
    useAlert(t('INTEGRATION_SETTINGS.SUBSTACK.API.CREATE_SUCCESS'));
  } catch {
    useAlert(t('INTEGRATION_SETTINGS.SUBSTACK.API.CREATE_ERROR'));
  }
};

const disconnect = async () => {
  try {
    await store.dispatch('integrations/deleteHook', {
      hookId: hook.value.id,
      appId: INTEGRATION_ID,
    });
    selectedInboxId.value = '';
    useAlert(t('INTEGRATION_SETTINGS.SUBSTACK.API.DELETE_SUCCESS'));
  } catch {
    useAlert(t('INTEGRATION_SETTINGS.SUBSTACK.API.DELETE_ERROR'));
  } finally {
    showDeleteModal.value = false;
  }
};

const copyAddress = async () => {
  await copyTextToClipboard(connectedInbox.value.email);
  useAlert(t('CONTACT_PANEL.COPY_SUCCESSFUL'));
};

onMounted(() => {
  store.dispatch('integrations/get', INTEGRATION_ID);
  store.dispatch('inboxes/get');
});
</script>

<template>
  <SettingsLayout :is-loading="uiFlags.isFetching && !isLoaded">
    <template #header>
      <BaseSettingsHeader
        :title="t('INTEGRATION_SETTINGS.SUBSTACK.HEADER')"
        :description="integration.description || ''"
        :feature-name="INTEGRATION_ID"
        :back-button-label="t('INTEGRATION_SETTINGS.HEADER')"
      />
    </template>
    <template #body>
      <div v-if="isLoaded" class="flex flex-col gap-5">
        <div
          v-if="connectedInbox"
          class="flex flex-col gap-5 px-6 py-5 rounded-xl outline outline-1 outline-n-container bg-n-card"
        >
          <div class="flex gap-4 justify-between items-start">
            <div class="flex flex-col gap-1">
              <h3 class="text-heading-2 text-n-slate-12">
                {{ t('INTEGRATION_SETTINGS.SUBSTACK.CONNECTED.TITLE') }}
              </h3>
              <p class="mb-0 text-body-main text-n-slate-11">
                {{
                  t('INTEGRATION_SETTINGS.SUBSTACK.CONNECTED.DESCRIPTION', {
                    inbox: connectedInbox.name,
                  })
                }}
              </p>
            </div>
            <Button
              ruby
              faded
              sm
              class="flex-shrink-0"
              :label="t('INTEGRATION_SETTINGS.SUBSTACK.CONNECTED.DISCONNECT')"
              @click="showDeleteModal = true"
            />
          </div>
          <ol class="flex flex-col gap-4 m-0 list-none">
            <li
              v-for="(step, index) in SETUP_STEPS"
              :key="step"
              class="flex gap-3 items-start"
            >
              <span
                class="flex flex-shrink-0 justify-center items-center rounded-full size-6 bg-n-alpha-2 text-label-small text-n-slate-12"
              >
                {{ index + 1 }}
              </span>
              <div class="flex flex-col gap-1 min-w-0">
                <span class="text-heading-3 text-n-slate-12">
                  {{ t(`INTEGRATION_SETTINGS.SUBSTACK.STEPS.${step}.TITLE`) }}
                </span>
                <span class="text-body-main text-n-slate-11">
                  {{
                    t(
                      `INTEGRATION_SETTINGS.SUBSTACK.STEPS.${step}.DESCRIPTION`,
                      { inbox: connectedInbox.name }
                    )
                  }}
                </span>
                <div
                  v-if="step === FORWARD_STEP"
                  class="flex flex-wrap gap-3 items-center mt-1"
                >
                  <span
                    class="px-3 py-1.5 font-mono break-all rounded-lg select-all bg-n-alpha-2 text-n-slate-12"
                  >
                    {{ connectedInbox.email }}
                  </span>
                  <Button
                    slate
                    faded
                    sm
                    icon="i-lucide-copy"
                    :label="t('INTEGRATION_SETTINGS.SUBSTACK.CONNECTED.COPY')"
                    @click="copyAddress"
                  />
                </div>
              </div>
            </li>
          </ol>
        </div>

        <div
          v-else
          class="flex flex-col gap-4 px-6 py-5 rounded-xl outline outline-1 outline-n-container bg-n-card"
        >
          <div class="flex flex-col gap-1">
            <h3 class="text-heading-2 text-n-slate-12">
              {{ t('INTEGRATION_SETTINGS.SUBSTACK.CHOOSE.TITLE') }}
            </h3>
            <p class="mb-0 text-body-main text-n-slate-11">
              {{
                emailInboxes.length
                  ? t('INTEGRATION_SETTINGS.SUBSTACK.CHOOSE.DESCRIPTION')
                  : t('INTEGRATION_SETTINGS.SUBSTACK.CHOOSE.EMPTY')
              }}
            </p>
          </div>
          <div
            v-if="emailInboxes.length"
            class="flex flex-wrap gap-3 items-center"
          >
            <Select
              v-model="selectedInboxId"
              :options="inboxOptions"
              :placeholder="
                t('INTEGRATION_SETTINGS.SUBSTACK.CHOOSE.PLACEHOLDER')
              "
              :aria-label="t('INTEGRATION_SETTINGS.SUBSTACK.CHOOSE.LABEL')"
            />
            <Button
              :label="t('INTEGRATION_SETTINGS.SUBSTACK.CHOOSE.SUBMIT')"
              :disabled="!selectedInboxId"
              :is-loading="uiFlags.isCreatingHook"
              @click="connect"
            />
          </div>
          <router-link
            :to="{
              name: 'settings_inboxes_page_channel',
              params: { sub_page: 'email' },
            }"
            class="self-start text-body-main text-n-blue-11 hover:underline"
          >
            {{ t('INTEGRATION_SETTINGS.SUBSTACK.CHOOSE.ADD_INBOX') }}
          </router-link>
        </div>

        <p class="mb-0 text-body-main text-n-slate-11">
          {{ t('INTEGRATION_SETTINGS.SUBSTACK.LIMITS') }}
        </p>
      </div>
    </template>
    <woot-delete-modal
      v-model:show="showDeleteModal"
      :on-close="() => (showDeleteModal = false)"
      :on-confirm="disconnect"
      :title="t('INTEGRATION_SETTINGS.SUBSTACK.DELETE.TITLE')"
      :message="t('INTEGRATION_SETTINGS.SUBSTACK.DELETE.MESSAGE')"
      :confirm-text="t('INTEGRATION_SETTINGS.SUBSTACK.DELETE.CONFIRM')"
      :reject-text="t('INTEGRATION_SETTINGS.SUBSTACK.DELETE.CANCEL')"
    />
  </SettingsLayout>
</template>
