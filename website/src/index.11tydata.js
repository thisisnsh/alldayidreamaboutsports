import faq from "./_data/faq.js";
import { featuresFor } from "./_lib/features.js";
export default { faqItems: faq.home, features: { ...featuresFor("/home", "", {}, 6), heading: "The app does the watching", mac: { title: "It lives in the menu bar", text: "Click it for yesterday, today and tomorrow. Click away and you're back in what you were doing." } } };
