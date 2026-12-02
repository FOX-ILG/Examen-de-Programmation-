const PDFDocument = require('pdfkit');

const money = (n) => `${Number(n).toFixed(2)} $`;
const fmtDate = (d) => new Date(d).toLocaleString('fr-FR');

function header(doc, title, subtitle) {
  doc.fontSize(20).fillColor('#1B4F72').text('Pharmacie StockShop', { continued: false });
  doc.fontSize(14).fillColor('#000').text(title);
  if (subtitle) doc.fontSize(10).fillColor('#666').text(subtitle);
  doc.moveDown();
  doc.fillColor('#000');
}

function table(doc, columns, rows) {
  const startX = doc.page.margins.left;
  const bottomMargin = doc.page.margins.bottom;
  const maxY = doc.page.height - bottomMargin;

  const drawHeader = () => {
    let x = startX;
    const y = doc.y;
    doc.font('Helvetica-Bold').fontSize(10).fillColor('#000');
    columns.forEach((c, i) => {
      doc.text(c.label, x, y, { width: c.width - 6, align: c.align || 'left' });
      x += c.width;
    });
    doc.moveTo(startX, doc.y - 2).lineTo(startX + columns.reduce((s, c) => s + c.width, 0), doc.y - 2).stroke('#999');
    doc.moveDown(0.5);
  };

  const drawRow = (cells) => {
    if (doc.y + 20 > maxY) {
      doc.addPage();
      drawHeader();
    }
    let x = startX;
    const y = doc.y;
    doc.font('Helvetica').fontSize(10).fillColor('#333');
    cells.forEach((c, i) => {
      doc.text(String(c ?? ''), x, y, { width: columns[i].width - 6, align: columns[i].align || 'left' });
      x += columns[i].width;
    });
    doc.y = y + 16;
  };

  drawHeader();
  rows.forEach((r) => drawRow(r));
  doc.moveDown();
}

function receiptPdf(sale) {
  const doc = new PDFDocument({ margin: 40 });
  header(doc, `Reçu de délivrance N° ${sale.id}`, `${fmtDate(sale.created_at)} — Pharmacien : ${sale.user_name}`);
  
  if (sale.customer_name) doc.font('Helvetica').text(`Patient : ${sale.customer_name}`).moveDown();
  
  table(doc,
    [{ label: 'Médicament', width: 230 }, { label: 'Qté', width: 50, align: 'right' },
     { label: 'Prix unit.', width: 110, align: 'right' }, { label: 'Total', width: 110, align: 'right' }],
    sale.items.map((i) => [
      i.product_name, 
      i.quantity, 
      money(i.unit_price), 
      money(Number((i.quantity * Number(i.unit_price)).toFixed(2)))
    ])
  );
  
  doc.font('Helvetica-Bold').fontSize(14).text(`TOTAL : ${money(sale.total)}`, { align: 'right' });
  doc.moveDown(2).font('Helvetica').fontSize(10).fillColor('#666').text('Merci de votre confiance. Soignez-vous bien !', { align: 'center' });
  
  doc.end();
  return doc;
}

function stockPdf(products) {
  const doc = new PDFDocument({ margin: 40 });
  header(doc, 'Rapport d\'inventaire', `Généré le ${fmtDate(new Date())}`);
  
  const value = products.reduce((s, p) => s + (p.stock * Number(p.cost_price)), 0);
  
  table(doc,
    [{ label: 'Médicament', width: 180 }, { label: 'Catégorie', width: 110 }, { label: 'Stock', width: 50, align: 'right' },
     { label: 'Min', width: 40, align: 'right' }, { label: 'Prix Public', width: 90, align: 'right' }],
    products.map((p) => [
      p.name + (p.stock <= p.min_stock ? '  (!)' : ''), 
      p.category_name || '-', 
      p.stock, 
      p.min_stock, 
      money(p.price)
    ])
  );
  
  doc.font('Helvetica-Bold').fontSize(12).text(`Valeur du stock (prix d'achat) : ${money(value)}`);
  doc.moveDown().font('Helvetica').fontSize(9).fillColor('#666').text('(!) = Rupture de stock imminente, à commander.');
  
  doc.end();
  return doc;
}

function salesPdf(sales, { from, to }) {
  const doc = new PDFDocument({ margin: 40 });
  header(doc, 'Journal des délivrances', `Période : ${from || 'début'} → ${to || "aujourd'hui"}`);
  
  table(doc,
    [{ label: 'N°', width: 40 }, { label: 'Date', width: 130 }, { label: 'Patient', width: 130 },
     { label: 'Vendeur', width: 100 }, { label: 'Total', width: 80, align: 'right' }],
    sales.map((s) => [
      s.id, 
      fmtDate(s.created_at), 
      s.customer_name || '-', 
      s.user_name, 
      money(s.total)
    ])
  );
  
  const total = sales.reduce((s, x) => s + Number(x.total), 0);
  doc.font('Helvetica-Bold').fontSize(12).text(`${sales.length} délivrance(s) — Chiffre d'affaires : ${money(total)}`, { align: 'right' });
  
  doc.end();
  return doc;
}

module.exports = { receiptPdf, stockPdf, salesPdf };