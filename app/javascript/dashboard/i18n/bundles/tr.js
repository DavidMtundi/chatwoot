const files = import.meta.glob('../locale/tr/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
