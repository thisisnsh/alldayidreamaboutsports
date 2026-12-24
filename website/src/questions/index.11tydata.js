import faq from "../_data/faq.js";
export default { faqItems: faq.groups.flatMap((g) => g.items) };
