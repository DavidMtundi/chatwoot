const files = import.meta.glob('../locale/no/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
