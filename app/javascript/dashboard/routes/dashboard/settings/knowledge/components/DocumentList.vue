<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import { picoSearch } from '@chatwoot/pico-search';
import { useAlert } from 'dashboard/composables';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';
import KnowledgeDocumentsAPI from 'dashboard/api/knowledgeDocuments';
import HoverActions from 'dashboard/components-next/hover-actions/HoverActions.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import {
  BaseTable,
  BaseTableCell,
  BaseTableRow,
} from 'dashboard/components-next/table';
import DocumentDialog from './DocumentDialog.vue';

const props = defineProps({
  searchQuery: { type: String, default: '' },
  // 'website' or 'pdf' while one is being added.
  addedType: { type: String, default: '' },
});

const emit = defineEmits(['closeDialog']);

const REFRESH_INTERVAL_MS = 3000;
const FAILURES = {
  unreachable: 'KNOWLEDGE.DOCUMENTS.FAILURES.UNREACHABLE',
  unsupported: 'KNOWLEDGE.DOCUMENTS.FAILURES.UNSUPPORTED',
  too_large: 'KNOWLEDGE.DOCUMENTS.FAILURES.TOO_LARGE',
  unreadable: 'KNOWLEDGE.DOCUMENTS.FAILURES.UNREADABLE',
  no_text: 'KNOWLEDGE.DOCUMENTS.FAILURES.NO_TEXT',
};

const { t } = useI18n();

const documents = ref([]);
const isLoading = ref(true);
const documentToDelete = ref(null);

const visibleDocuments = computed(() => {
  const query = props.searchQuery.trim();
  return query
    ? picoSearch(documents.value, query, ['title', 'url', 'file_name'])
    : documents.value;
});

const headers = computed(() => [t('KNOWLEDGE.DOCUMENTS.NAME'), '']);

const emptyMessage = computed(() => {
  if (isLoading.value) return t('KNOWLEDGE.DOCUMENTS.LOADING');
  return documents.value.length
    ? t('KNOWLEDGE.DOCUMENTS.NO_RESULTS')
    : t('KNOWLEDGE.DOCUMENTS.EMPTY');
});

const rowActions = computed(() => [
  {
    key: 'sync',
    icon: 'i-lucide-refresh-cw',
    label: t('KNOWLEDGE.DOCUMENTS.READ_AGAIN'),
  },
  {
    key: 'delete',
    icon: 'i-woot-bin',
    label: t('KNOWLEDGE.LIST.DELETE'),
    danger: true,
  },
]);

const statusOf = ({ status, failure_reason: reason, sections_count: count }) => {
  if (status === 'pending') return t('KNOWLEDGE.DOCUMENTS.READING');
  if (status === 'failed') return t(FAILURES[reason]);
  return t('KNOWLEDGE.DOCUMENTS.READY', { count }, count);
};

const fetchDocuments = async () => {
  const { data } = await KnowledgeDocumentsAPI.get();
  documents.value = data.payload;
};

const showSaved = saved => {
  documents.value = [
    ...documents.value.filter(({ id }) => id !== saved.id),
    saved,
  ].sort((a, b) => a.title.localeCompare(b.title));
};

const readAgain = async ({ id }) => {
  try {
    const { data } = await KnowledgeDocumentsAPI.sync(id);
    showSaved(data);
  } catch (error) {
    useAlert(parseAPIErrorResponse(error));
  }
};

const deleteDocument = async () => {
  const { id } = documentToDelete.value;
  documentToDelete.value = null;
  try {
    await KnowledgeDocumentsAPI.delete(id);
    documents.value = documents.value.filter(document => document.id !== id);
    useAlert(t('KNOWLEDGE.DOCUMENTS.DELETED'));
  } catch (error) {
    useAlert(parseAPIErrorResponse(error));
  }
};

const onRowAction = (key, document) => {
  if (key === 'sync') readAgain(document);
  if (key === 'delete') documentToDelete.value = document;
};

// Documents are read in the background, so their status changes after they are added.
useIntervalFn(() => {
  if (documents.value.some(({ status }) => status === 'pending')) {
    fetchDocuments().catch(() => {});
  }
}, REFRESH_INTERVAL_MS);

onMounted(async () => {
  try {
    await fetchDocuments();
  } catch {
    useAlert(t('KNOWLEDGE.DOCUMENTS.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <BaseTable
    :headers="headers"
    :items="visibleDocuments"
    :no-data-message="emptyMessage"
  >
    <template #row="{ items }">
      <BaseTableRow
        v-for="document in items"
        :key="document.id"
        :item="document"
        class="group"
      >
        <BaseTableCell class="w-full max-w-0">
          <div class="flex items-center min-w-0 gap-3">
            <Icon
              :icon="document.url ? 'i-lucide-globe' : 'i-lucide-file-text'"
              class="flex-shrink-0 size-4 text-n-slate-11"
            />
            <div class="flex flex-col min-w-0 gap-1">
              <span class="truncate text-body-main text-n-slate-12">
                {{ document.title }}
              </span>
              <a
                v-if="document.url"
                :href="document.url"
                target="_blank"
                rel="noopener noreferrer"
                class="truncate text-body-main text-n-slate-11"
              >
                {{ document.url }}
              </a>
              <span v-else class="truncate text-body-main text-n-slate-11">
                {{ document.file_name }}
              </span>
              <span
                class="text-body-main"
                :class="
                  document.status === 'failed'
                    ? 'text-n-ruby-11'
                    : 'text-n-slate-11'
                "
              >
                {{ statusOf(document) }}
              </span>
            </div>
          </div>
        </BaseTableCell>
        <BaseTableCell align="end">
          <HoverActions
            :actions="rowActions"
            @action="key => onRowAction(key, document)"
          />
        </BaseTableCell>
      </BaseTableRow>
    </template>
  </BaseTable>

  <DocumentDialog
    v-if="addedType"
    :type="addedType"
    @saved="showSaved"
    @close="emit('closeDialog')"
  />

  <woot-delete-modal
    :show="Boolean(documentToDelete)"
    :on-close="() => (documentToDelete = null)"
    :on-confirm="deleteDocument"
    :title="t('KNOWLEDGE.DOCUMENTS.DELETE_TITLE')"
    :message="t('KNOWLEDGE.DOCUMENTS.DELETE_MESSAGE')"
    :message-value="documentToDelete?.title"
    :confirm-text="t('KNOWLEDGE.DELETE.CONFIRM')"
    :reject-text="t('KNOWLEDGE.DELETE.CANCEL')"
  />
</template>
