import faq from "./_data/faq.js";
import { featuresFor } from "./_lib/features.js";
const homeFeatures = featuresFor("/home", "", {}, 6);
export default { faqItems: faq.home, features: { heading: "The app does the watching", list: homeFeatures.list.map((x) => (x.key === "mac" ? { ...x, title: "It lives in the menu bar", text: "Click it for yesterday, today and tomorrow. Click away and you're back in what you were doing." } : x)) } };
