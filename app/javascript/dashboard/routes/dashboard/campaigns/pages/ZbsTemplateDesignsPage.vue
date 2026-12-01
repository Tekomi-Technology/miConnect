<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useMapGetter } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';
import { INBOX_TYPES } from 'dashboard/helper/inbox';
import ZbsTemplateDesignsAPI from 'dashboard/api/zbsTemplateDesigns';

import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';

const { t } = useI18n();
const router = useRouter();
const inboxes = useMapGetter('inboxes/getInboxes');

const zaloOaInboxes = computed(() =>
  inboxes.value.filter(inbox => inbox.channel_type === INBOX_TYPES.ZALO_OA)
);
const inboxOptions = computed(() =>
  zaloOaInboxes.value.map(inbox => ({ value: inbox.id, label: inbox.name }))
);

const selectedInboxId = ref(zaloOaInboxes.value[0]?.id || '');
const designs = ref([]);
const isLoading = ref(false);

const STATUS_CLASSES = {
  draft: 'bg-n-alpha-2 text-n-slate-11',
  pending_review: 'bg-n-amber-3 text-n-amber-11',
  enabled: 'bg-n-teal-3 text-n-teal-11',
  rejected: 'bg-n-ruby-3 text-n-ruby-11',
  disabled: 'bg-n-alpha-2 text-n-slate-11',
};
const statusLabel = status =>
  ({
    draft: t('ZBS_DESIGNER.STATUS.DRAFT'),
    pending_review: t('ZBS_DESIGNER.STATUS.PENDING_REVIEW'),
    enabled: t('ZBS_DESIGNER.STATUS.ENABLED'),
    rejected: t('ZBS_DESIGNER.STATUS.REJECTED'),
    disabled: t('ZBS_DESIGNER.STATUS.DISABLED'),
  })[status];
const isEditable = design => ['draft', 'rejected'].includes(design.status);

const loadDesigns = async () => {
  if (!selectedInboxId.value) return;
  isLoading.value = true;
  try {
    const { data } = await ZbsTemplateDesignsAPI.getAll(selectedInboxId.value);
    designs.value = data;
  } finally {
    isLoading.value = false;
  }
};

const openEditor = designId => {
  router.push({
    name: designId
      ? 'campaigns_zbs_template_edit'
      : 'campaigns_zbs_template_new',
    params: { inboxId: selectedInboxId.value, designId },
  });
};

const deleteDesign = async design => {
  await ZbsTemplateDesignsAPI.delete(selectedInboxId.value, design.id);
  useAlert(t('ZBS_DESIGNER.LIST.DELETED'));
  loadDesigns();
};

watch(zaloOaInboxes, value => {
  if (!selectedInboxId.value && value.length) {
    selectedInboxId.value = value[0].id;
  }
});
watch(selectedInboxId, loadDesigns, { immediate: true });
</script>

<template>
  <section class="flex flex-col w-full h-full overflow-hidden bg-n-surface-1">
    <header class="px-6">
      <div
        class="flex flex-wrap items-center justify-between w-full max-w-5xl gap-3 py-5 mx-auto"
      >
        <span class="text-heading-1 text-n-slate-12">
          {{ t('ZBS_DESIGNER.LIST.HEADER_TITLE') }}
        </span>
        <div class="flex items-center gap-2">
          <Select
            v-if="inboxOptions.length > 1"
            v-model="selectedInboxId"
            :options="inboxOptions"
          />
          <Button
            :label="t('ZBS_DESIGNER.LIST.NEW')"
            icon="i-lucide-plus"
            size="sm"
            :disabled="!selectedInboxId"
            @click="openEditor()"
          />
        </div>
      </div>
    </header>
    <main class="flex-1 px-6 overflow-y-auto">
      <div class="flex flex-col w-full max-w-5xl gap-3 py-4 mx-auto">
        <p class="mb-0 text-sm text-n-slate-11">
          {{ t('ZBS_DESIGNER.LIST.DESCRIPTION') }}
        </p>
        <div v-if="isLoading" class="flex justify-center py-10">
          <Spinner />
        </div>
        <p v-else-if="!designs.length" class="mb-0 text-sm text-n-slate-11">
          {{ t('ZBS_DESIGNER.LIST.EMPTY') }}
        </p>
        <template v-else>
          <div
            v-for="design in designs"
            :key="design.id"
            class="flex flex-wrap items-center justify-between gap-3 px-4 py-3 border rounded-xl border-n-weak"
          >
            <div class="flex flex-col min-w-0 gap-1">
              <div class="flex items-center gap-2">
                <span class="text-sm font-medium truncate text-n-slate-12">
                  {{ design.name }}
                </span>
                <span
                  class="px-2 py-0.5 text-xs rounded-md"
                  :class="STATUS_CLASSES[design.status]"
                >
                  {{ statusLabel(design.status) }}
                </span>
              </div>
              <span
                v-if="design.status === 'rejected' && design.rejection_reason"
                class="text-xs text-n-ruby-11"
              >
                {{
                  t('ZBS_DESIGNER.LIST.REJECTED_REASON', {
                    reason: design.rejection_reason,
                  })
                }}
              </span>
              <span
                v-if="design.zalo_template_id"
                class="text-xs text-n-slate-11"
              >
                {{
                  t('ZBS_DESIGNER.LIST.ZALO_ID', {
                    id: design.zalo_template_id,
                  })
                }}
              </span>
            </div>
            <div class="flex items-center gap-2">
              <Button
                :label="
                  isEditable(design)
                    ? t('ZBS_DESIGNER.LIST.EDIT')
                    : t('ZBS_DESIGNER.LIST.VIEW')
                "
                size="sm"
                slate
                faded
                @click="openEditor(design.id)"
              />
              <Button
                v-if="isEditable(design)"
                icon="i-lucide-trash"
                size="sm"
                ruby
                faded
                @click="deleteDesign(design)"
              />
            </div>
          </div>
        </template>
      </div>
    </main>
  </section>
</template>
