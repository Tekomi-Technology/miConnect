<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { ZALO_BANK_BINS } from 'dashboard/helper/zaloBankBins';

import Input from 'dashboard/components-next/input/Input.vue';
import Select from 'dashboard/components-next/select/Select.vue';

// The block that payment (3), voucher (4) and rating (5) ZBS templates add to the body.
defineProps({
  templateType: { type: Number, required: true },
});

const payment = defineModel('payment', { type: Object, required: true });
const voucher = defineModel('voucher', { type: Object, required: true });
const rating = defineModel('rating', { type: Object, required: true });

const { t } = useI18n();

const bankOptions = ZALO_BANK_BINS.map(bank => ({
  value: bank.bin,
  label: `${bank.name} (${bank.bin})`,
}));
const ratingOptions = computed(() => [
  { value: 'five_stars', label: t('ZBS_DESIGNER.RATING.FIVE_STARS') },
  { value: 'five_emotions', label: t('ZBS_DESIGNER.RATING.FIVE_EMOTIONS') },
  { value: 'three_emotions', label: t('ZBS_DESIGNER.RATING.THREE_EMOTIONS') },
]);
</script>

<template>
  <div v-if="templateType === 3" class="flex flex-col gap-3">
    <span class="text-sm font-medium text-n-slate-12">
      {{ t('ZBS_DESIGNER.PAYMENT.TITLE') }}
    </span>
    <p class="mb-0 text-xs text-n-slate-11">
      {{ t('ZBS_DESIGNER.PAYMENT.HINT') }}
    </p>
    <div class="flex flex-col gap-1">
      <span class="text-sm text-n-slate-12">
        {{ t('ZBS_DESIGNER.PAYMENT.BANK') }}
      </span>
      <Select
        v-model="payment.bank_code"
        :options="bankOptions"
        :placeholder="t('ZBS_DESIGNER.PAYMENT.BANK_PLACEHOLDER')"
      />
    </div>
    <Input
      v-model="payment.account_name"
      :label="t('ZBS_DESIGNER.PAYMENT.ACCOUNT_NAME')"
    />
    <Input
      v-model="payment.bank_account"
      :label="t('ZBS_DESIGNER.PAYMENT.ACCOUNT_NUMBER')"
    />
    <Input
      v-model="payment.amount"
      :label="t('ZBS_DESIGNER.PAYMENT.AMOUNT')"
      :placeholder="t('ZBS_DESIGNER.PAYMENT.AMOUNT_PLACEHOLDER')"
    />
    <Input
      v-model="payment.note"
      :label="t('ZBS_DESIGNER.PAYMENT.NOTE')"
      :placeholder="t('ZBS_DESIGNER.PAYMENT.NOTE_PLACEHOLDER')"
    />
  </div>

  <div v-else-if="templateType === 4" class="flex flex-col gap-3">
    <span class="text-sm font-medium text-n-slate-12">
      {{ t('ZBS_DESIGNER.VOUCHER.TITLE') }}
    </span>
    <p class="mb-0 text-xs text-n-slate-11">
      {{ t('ZBS_DESIGNER.VOUCHER.HINT') }}
    </p>
    <Input v-model="voucher.name" :label="t('ZBS_DESIGNER.VOUCHER.NAME')" />
    <Input
      v-model="voucher.condition"
      :label="t('ZBS_DESIGNER.VOUCHER.CONDITION')"
    />
    <div class="flex flex-wrap gap-3">
      <Input
        v-model="voucher.start_date"
        class="flex-1"
        :label="t('ZBS_DESIGNER.VOUCHER.START_DATE')"
        :placeholder="t('ZBS_DESIGNER.VOUCHER.DATE_PLACEHOLDER')"
      />
      <Input
        v-model="voucher.end_date"
        class="flex-1"
        :label="t('ZBS_DESIGNER.VOUCHER.END_DATE')"
        :placeholder="t('ZBS_DESIGNER.VOUCHER.DATE_PLACEHOLDER')"
      />
    </div>
    <Input
      v-model="voucher.voucher_code"
      :label="t('ZBS_DESIGNER.VOUCHER.CODE')"
      :placeholder="t('ZBS_DESIGNER.VOUCHER.CODE_PLACEHOLDER')"
    />
  </div>

  <div v-else-if="templateType === 5" class="flex flex-col gap-3">
    <span class="text-sm font-medium text-n-slate-12">
      {{ t('ZBS_DESIGNER.RATING.TITLE') }}
    </span>
    <p class="mb-0 text-xs text-n-slate-11">
      {{ t('ZBS_DESIGNER.RATING.HINT') }}
    </p>
    <Select v-model="rating.option" :options="ratingOptions" />
    <div
      v-for="item in rating.items"
      :key="item.rate"
      class="flex flex-col gap-2 p-3 border rounded-xl border-n-weak"
    >
      <span class="text-xs font-medium text-n-slate-11">
        {{ t('ZBS_DESIGNER.RATING.LEVEL', { rate: item.rate }) }}
      </span>
      <Input
        v-model="item.title"
        size="sm"
        :placeholder="t('ZBS_DESIGNER.RATING.ITEM_TITLE')"
      />
      <Input
        v-model="item.question"
        size="sm"
        :placeholder="t('ZBS_DESIGNER.RATING.QUESTION')"
      />
      <Input
        v-model="item.answers_text"
        size="sm"
        :placeholder="t('ZBS_DESIGNER.RATING.ANSWERS')"
      />
      <Input
        v-model="item.thanks"
        size="sm"
        :placeholder="t('ZBS_DESIGNER.RATING.THANKS')"
      />
      <Input
        v-model="item.description"
        size="sm"
        :placeholder="t('ZBS_DESIGNER.RATING.DESCRIPTION')"
      />
    </div>
  </div>
</template>
