// Wrapper forwarding to the upgraded high-detail GGX PBR + AI triplanar baker (convoy_pbr.mjs).
import { bakeConvoyModel } from './convoy_pbr.mjs';

const target = process.argv[2];
if (target === 'HARV' || target === 'FV') {
  bakeConvoyModel(target);
} else {
  bakeConvoyModel('HARV');
  bakeConvoyModel('FV');
}
