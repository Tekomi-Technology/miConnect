<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { ZALO_BANK_BINS } from 'dashboard/helper/zaloBankBins';

// How a ready-made ZBS template looks in Zalo, with sample values for its parameters. The unit's own
// logo, image, bank account and voucher show when given; otherwise placeholders stand in for them.
const props = defineProps({
  preset: { type: Object, required: true },
  header: { type: Object, default: () => ({}) },
  payment: { type: Object, default: () => ({}) },
  voucher: { type: Object, default: () => ({}) },
});

const { t } = useI18n();

const PARAM_PATTERN = /<([a-zA-Z0-9_]+)>/g;

const headerType = computed(
  () => props.header.type || props.preset.header_types[0]
);
const bankName = computed(
  () => ZALO_BANK_BINS.find(bank => bank.bin === props.payment.bank_code)?.name
);
const sampleFor = name =>
  props.preset.params.find(param => param.name === name)?.sample_value ||
  `<${name}>`;
const preview = text =>
  (text || '').replace(PARAM_PATTERN, (_, name) => sampleFor(name));
</script>

<template>
  <div
    class="flex flex-col gap-2 p-3 text-sm border rounded-xl border-n-weak bg-n-solid-1 text-n-slate-12"
  >
    <template v-if="headerType === 'image'">
      <img
        v-if="header.image?.preview"
        :src="header.image.preview"
        :alt="t('ZBS_DESIGNER.EDITOR.IMAGE_SLOT')"
        class="w-full rounded-lg"
      />
      <div
        v-else
        class="flex items-center justify-center w-full text-xs border border-dashed rounded-lg aspect-video border-n-strong text-n-slate-10"
      >
        {{ t('ZBS_DESIGNER.PREVIEW.IMAGE') }}
      </div>
    </template>
    <template v-else>
      <img
        v-if="header.light?.preview"
        :src="header.light.preview"
        :alt="t('ZBS_DESIGNER.EDITOR.LOGO_LIGHT')"
        class="self-start object-contain h-6"
      />
      <div
        v-else
        class="flex items-center justify-center self-start h-6 px-3 text-xs border border-dashed rounded w-28 border-n-strong text-n-slate-10"
      >
        {{ t('ZBS_DESIGNER.PREVIEW.LOGO') }}
      </div>
    </template>
    <p class="mb-0 font-medium">{{ preview(preset.title) }}</p>
    <template v-for="(block, index) in preset.blocks" :key="index">
      <p v-if="block.type === 'paragraph'" class="mb-0 whitespace-pre-line">
        {{ preview(block.text) }}
      </p>
      <div v-else class="flex flex-col gap-1 pt-2 border-t border-n-weak">
        <div
          v-for="(row, rowIndex) in block.rows"
          :key="rowIndex"
          class="flex justify-between gap-3"
        >
          <span class="text-n-slate-11">{{ row.title }}</span>
          <span class="text-end">{{ preview(row.value) }}</span>
        </div>
      </div>
    </template>
    <template v-if="preset.template_type === 3">
      <div class="flex flex-col gap-1 p-2 rounded-lg bg-n-alpha-2">
        <span class="text-xs text-n-slate-11">
          {{ bankName || t('ZBS_DESIGNER.PREVIEW.BANK') }}
        </span>
        <span>
          {{ payment.account_name || t('ZBS_DESIGNER.PREVIEW.ACCOUNT_NAME') }}
        </span>
        <span>
          {{ payment.bank_account || t('ZBS_DESIGNER.PREVIEW.ACCOUNT_NUMBER') }}
        </span>
        <span class="font-medium">{{ preview(preset.payment.amount) }}</span>
      </div>
      <span class="py-1 text-center rounded-lg bg-n-alpha-2">
        {{ t('ZBS_DESIGNER.PAYMENT.FIXED_BUTTON') }}
      </span>
    </template>
    <template v-else-if="preset.template_type === 4">
      <div
        class="flex flex-col gap-1 p-2 border border-dashed rounded-lg border-n-strong"
      >
        <span class="font-medium">
          {{ voucher.name || t('ZBS_DESIGNER.PREVIEW.VOUCHER_NAME') }}
        </span>
        <span class="text-xs text-n-slate-11">
          {{ voucher.condition || t('ZBS_DESIGNER.PREVIEW.VOUCHER_CONDITION') }}
        </span>
        <span>{{ preview(preset.voucher.voucher_code) }}</span>
        <span class="text-xs text-n-slate-11">
          {{ preview(preset.voucher.end_date) }}
        </span>
      </div>
      <span class="py-1 text-center rounded-lg bg-n-alpha-2">
        {{ t('ZBS_DESIGNER.VOUCHER.FIXED_BUTTON') }}
      </span>
    </template>
    <div
      v-else-if="preset.template_type === 5"
      class="flex justify-center gap-2 py-2 text-lg text-n-amber-9"
    >
      <span
        v-for="item in preset.rating.items"
        :key="item.rate"
        class="i-lucide-star"
      />
    </div>
    <div v-if="preset.buttons.length" class="flex flex-col gap-1 pt-1">
      <span
        v-for="(button, index) in preset.buttons"
        :key="index"
        class="py-1 text-center rounded-lg bg-n-alpha-2"
      >
        {{ button.title }}
      </span>
    </div>
  </div>
</template>
