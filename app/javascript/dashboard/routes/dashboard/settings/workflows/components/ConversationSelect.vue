<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useDebounceFn } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import SearchAPI from 'dashboard/api/search';
import ComboBox from 'dashboard/components-next/combobox/ComboBox.vue';

const SEARCH_DELAY_MS = 300;

const conversationId = defineModel({ type: [String, Number], default: '' });

const { t } = useI18n();
const { run, isPending } = useAbortableRequest();
const options = ref([]);
// Keeps the chosen conversation readable when a new search no longer lists it.
const selectedLabel = ref('');

const toOption = ({ id, contact, additional_attributes: attributes }) => ({
  value: id,
  label: [`#${id}`, contact?.name || contact?.email, attributes?.mail_subject]
    .filter(Boolean)
    .join(' · '),
});

// An empty search lists the newest conversations.
const loadConversations = async q => {
  try {
    const response = await run(signal =>
      SearchAPI.conversations({ q, signal })
    );
    if (!response) return;
    options.value = response.data.payload.conversations.map(toOption);
  } catch {
    options.value = [];
    useAlert(t('WORKFLOWS.TEST.LOAD_ERROR'));
  }
};

const searchConversations = useDebounceFn(loadConversations, SEARCH_DELAY_MS);

const selectConversation = id => {
  const selected = options.value.find(option => option.value === id);
  selectedLabel.value = selected?.label ?? '';
  conversationId.value = id;
};
</script>

<template>
  <div class="flex flex-col gap-1">
    <span class="text-sm font-medium text-n-slate-12">
      {{ t('WORKFLOWS.TEST.CONVERSATION') }}
    </span>
    <ComboBox
      :model-value="conversationId"
      :options="options"
      :display-label="selectedLabel"
      :placeholder="t('WORKFLOWS.TEST.PLACEHOLDER')"
      :search-placeholder="t('WORKFLOWS.TEST.SEARCH_PLACEHOLDER')"
      :empty-state="t('WORKFLOWS.TEST.NO_CONVERSATIONS')"
      :loading="isPending"
      use-api-results
      @open="loadConversations('')"
      @search="searchConversations"
      @update:model-value="selectConversation"
    />
  </div>
</template>
