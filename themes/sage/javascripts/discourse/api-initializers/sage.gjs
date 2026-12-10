import { apiInitializer } from "discourse/lib/api";
import SageHome from "../components/sage-home.gjs";

export default apiInitializer((api) => {
  api.renderInOutlet("custom-homepage", SageHome);
});
