"use strict";

const {validateCreateProductInput} = require("./createProductContract");

function validateUpdateProductInput(data) {
  if (!data || typeof data !== "object" || Array.isArray(data) ||
      Object.keys(data).some((key) => !["requestId", "productId", "product", "editContract", "stockIntent", "queryOnly"].includes(key))) {
    throw new TypeError("Payload de updateProduct inválido.");
  }
  if(data.editContract!=="simple-product-edit-1")throw new TypeError("Atualize a Web para o contrato de edição segura.");
  if(data.queryOnly!==undefined&&typeof data.queryOnly!=="boolean")throw new TypeError("queryOnly inválido.");
  const stockIntent=require('./simpleProductStockIntent').validate(data.stockIntent);
  const {productId} = data;
  if (typeof productId !== "string" || !productId || productId.trim() !== productId ||
      productId.includes("/")) throw new TypeError("productId inválido.");
  const normalized = validateCreateProductInput({
    requestId: data.requestId, product: data.product, categoryIds: [],
  });
  return {
    requestId: normalized.requestId, productId, product: normalized.product,stockIntent,queryOnly:data.queryOnly===true,
    codSupplied: Object.prototype.hasOwnProperty.call(data.product, "cod"),
  };
}

module.exports = {validateUpdateProductInput};
