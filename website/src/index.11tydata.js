import faq from "./_data/faq.js";
import { featuresFor } from "./_lib/features.js";
export default { faqItems: faq.home, features: { ...featuresFor("/home", "", {}, 6), heading: "The app does the watching" } };
